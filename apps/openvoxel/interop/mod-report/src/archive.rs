//! A deliberately narrow, single-disk ZIP profile. Validate names and layout before
//! opening a metadata stream. No archive-supplied path is ever passed to the OS.
use crate::{Check, Problem};
use flate2::{Decompress, FlushDecompress, Status};
use std::collections::BTreeMap;
use std::fs::{self, File, OpenOptions};
use std::io::{Read, Seek, SeekFrom};
use std::path::Path;

const MAX_ARCHIVE: u64 = 256 * 1024 * 1024;
const MAX_ENTRIES: usize = 16_384;
const MAX_DIRECTORY: usize = 8 * 1024 * 1024;
const MAX_EXTRA: usize = 4 * 1024;
const MAX_NAME: usize = 1024;
const MAX_METADATA: usize = 128 * 1024;
const MAX_METADATA_TOTAL: usize = 512 * 1024;
const DESCRIPTOR: u16 = 1 << 3;

struct Entry {
    flags: u16,
    method: u16,
    checksum: u32,
    compressed: u32,
    original: u32,
    offset: u64,
}

pub(crate) struct Archive {
    file: File,
    entries: BTreeMap<String, Entry>,
    remaining: usize,
}

// All fixed offsets below are within a header of known length returned by
// take() or read_at(). Variable spans must fit in the enclosing record.
fn u16_at(data: &[u8], n: usize) -> u16 {
    u16::from_le_bytes([data[n], data[n + 1]])
}

fn u32_at(data: &[u8], n: usize) -> u32 {
    u32::from_le_bytes([data[n], data[n + 1], data[n + 2], data[n + 3]])
}

fn take<'a>(remaining: &mut &'a [u8], count: usize) -> Check<&'a [u8]> {
    let (bytes, rest) = remaining
        .split_at_checked(count)
        .ok_or_else(|| Problem::invalid("Truncated ZIP record."))?;
    *remaining = rest;
    Ok(bytes)
}

fn read_at(file: &mut File, offset: u64, count: usize) -> Check<Vec<u8>> {
    file.seek(SeekFrom::Start(offset))?;
    let mut buffer = vec![0; count];
    file.read_exact(&mut buffer)?;
    Ok(buffer)
}

pub(crate) fn is_plain(text: &str) -> bool {
    !text.chars().any(|c| c.is_control() || matches!(c, '\u{061c}' | '\u{200e}'..='\u{200f}' | '\u{2028}'..='\u{202e}' | '\u{2066}'..='\u{2069}'))
}

pub(crate) fn valid_file_path(name: &str) -> bool {
    name.len() <= MAX_NAME
        && !name.contains(['\\', ':'])
        && is_plain(name)
        && name.split('/').count() <= 64
        && name.split('/').all(|part| !matches!(part, "" | "." | ".."))
}

fn validate_name(raw: &[u8]) -> Check<String> {
    let name =
        std::str::from_utf8(raw).map_err(|_| Problem::unsupported("ZIP paths must be UTF-8."))?;
    let base = name.strip_suffix('/').unwrap_or(name);
    if !valid_file_path(base) {
        return Err(Problem::ambiguous("Noncanonical or unsafe ZIP path."));
    }
    for canonical in ["fabric.mod.json", "META-INF/MANIFEST.MF"] {
        if base.eq_ignore_ascii_case(canonical) && name != canonical {
            return Err(Problem::ambiguous(
                "A reserved metadata path has a noncanonical spelling.",
            ));
        }
    }
    Ok(name.to_owned())
}

fn validate_extra(mut raw: &[u8]) -> Check<()> {
    while !raw.is_empty() {
        let field = take(&mut raw, 4)?;
        match u16_at(field, 0) {
            0x0001 => {
                return Err(Problem::unsupported(
                    "ZIP64 is outside the supported ZIP profile.",
                ));
            }
            0x7075 => {
                return Err(Problem::ambiguous(
                    "An alternative Unicode ZIP filename is present.",
                ));
            }
            0x9901 => {
                return Err(Problem::unsupported(
                    "Encrypted ZIP records are unsupported.",
                ));
            }
            _ => {}
        }
        take(&mut raw, usize::from(u16_at(field, 2)))?;
    }
    Ok(())
}

fn directory(file: &mut File, length: u64) -> Check<(usize, u64, Vec<u8>)> {
    const END: usize = 22;
    if length > MAX_ARCHIVE {
        return Err(Problem::limit("The file exceeds 256 MiB."));
    }
    if length < END as u64 {
        return Err(Problem::invalid("Missing ZIP end record."));
    }
    let tail_len = (length as usize).min(END + u16::MAX as usize);
    let start = length - tail_len as u64;
    let tail = read_at(file, start, tail_len)?;
    let mut ends = (0..=tail_len - END).filter(|&i| {
        u32_at(&tail, i) == 0x06054b50 && i + END + usize::from(u16_at(&tail, i + 20)) == tail_len
    });
    let index = ends
        .next()
        .ok_or_else(|| Problem::invalid("Missing or truncated ZIP end record."))?;
    if ends.next().is_some() {
        return Err(Problem::ambiguous("Multiple possible ZIP end records."));
    }
    let end = &tail[index..];
    if u32_at(end, 4) != 0 || u16_at(end, 8) != u16_at(end, 10) {
        return Err(Problem::unsupported("Split archives are unsupported."));
    }
    let count = u16_at(end, 10);
    let size = u32_at(end, 12);
    let offset = u32_at(end, 16);
    if count == u16::MAX || size == u32::MAX || offset == u32::MAX {
        return Err(Problem::unsupported(
            "ZIP64 is outside the supported ZIP profile.",
        ));
    }
    if usize::from(count) > MAX_ENTRIES || size as usize > MAX_DIRECTORY {
        return Err(Problem::limit(
            "The ZIP directory exceeds 16,384 entries or 8 MiB.",
        ));
    }
    if u64::from(offset) + u64::from(size) != start + index as u64 {
        return Err(Problem::invalid(
            "The ZIP directory does not end at the declared boundary.",
        ));
    }
    let offset = u64::from(offset);
    Ok((
        usize::from(count),
        offset,
        read_at(file, offset, size as usize)?,
    ))
}

fn central_entry(bytes: &mut &[u8]) -> Check<(String, Entry)> {
    let header = take(bytes, 46)?;
    if u32_at(header, 0) != 0x02014b50 {
        return Err(Problem::invalid("Bad central directory signature."));
    }
    let entry = Entry {
        flags: u16_at(header, 8),
        method: u16_at(header, 10),
        checksum: u32_at(header, 16),
        compressed: u32_at(header, 20),
        original: u32_at(header, 24),
        offset: u64::from(u32_at(header, 42)),
    };
    if u16_at(header, 34) != 0 {
        return Err(Problem::unsupported("A ZIP entry spans disks."));
    }
    if entry.compressed == u32::MAX
        || entry.original == u32::MAX
        || entry.offset == u64::from(u32::MAX)
    {
        return Err(Problem::unsupported("ZIP64 entries are unsupported."));
    }
    // Allow UTF-8, optional descriptors and DEFLATE tuning bits only.
    if entry.flags & !0x080e != 0 || !matches!(entry.method, 0 | 8) {
        return Err(Problem::unsupported(
            "Only unencrypted stored or DEFLATE entries are supported.",
        ));
    }
    if entry.method == 0 && (entry.original != entry.compressed || entry.flags & 6 != 0) {
        return Err(Problem::invalid("Inconsistent stored entry."));
    }
    let name_len = usize::from(u16_at(header, 28));
    let extra_len = usize::from(u16_at(header, 30));
    let comment_len = usize::from(u16_at(header, 32));
    if name_len > MAX_NAME || extra_len > MAX_EXTRA || comment_len > MAX_EXTRA {
        return Err(Problem::limit(
            "A ZIP filename, extra field or entry comment exceeds its limit.",
        ));
    }
    let name = validate_name(take(bytes, name_len)?)?;
    validate_extra(take(bytes, extra_len)?)?;
    take(bytes, comment_len)?;
    let kind = u16_at(header, 40) & 0o170000;
    let unix = matches!(header[5], 3 | 19);
    if unix && !matches!(kind, 0 | 0o040000 | 0o100000) {
        return Err(Problem::unsupported(
            "ZIP symlinks and special files are unsupported.",
        ));
    }
    if unix && kind != 0 && (kind == 0o040000) != name.ends_with('/') {
        return Err(Problem::ambiguous(
            "ZIP file type conflicts with the entry name.",
        ));
    }
    if name.ends_with('/') && entry.original != 0 {
        return Err(Problem::ambiguous("A ZIP directory declares content."));
    }
    Ok((name, entry))
}

// Check both sources of ZIP metadata, including data descriptors used by streaming
// writers. Require a contiguous layout so an overlapping or unindexed local entry
// cannot redirect a metadata read into a different member.
fn validate_local(
    file: &mut File,
    name: &str,
    entry: &mut Entry,
    next: u64,
    remaining: &mut usize,
) -> Check<()> {
    if entry.offset + 30 > next {
        return Err(Problem::ambiguous("Overlapping ZIP members."));
    }
    let header = read_at(file, entry.offset, 30)?;
    if u32_at(&header, 0) != 0x04034b50 {
        return Err(Problem::invalid("Bad local file header."));
    }
    if u16_at(&header, 6) != entry.flags
        || u16_at(&header, 8) != entry.method
        || usize::from(u16_at(&header, 26)) != name.len()
    {
        return Err(Problem::ambiguous(
            "Local and central ZIP headers disagree.",
        ));
    }
    let descriptor = entry.flags & DESCRIPTOR != 0;
    let expected = [entry.checksum, entry.compressed, entry.original];
    for (i, field) in expected.iter().enumerate() {
        let local = u32_at(&header, 14 + 4 * i);
        if local != *field && !(descriptor && local == 0) {
            return Err(Problem::ambiguous(
                "Local and central sizes or checksums disagree.",
            ));
        }
    }
    let extra_len = usize::from(u16_at(&header, 28));
    let variable = extra_len + name.len();
    if extra_len > MAX_EXTRA || 30 + variable > *remaining {
        return Err(Problem::limit(
            "Local ZIP headers exceed the metadata budget.",
        ));
    }
    *remaining -= 30 + variable;
    let content = entry.offset + 30 + variable as u64;
    let end = content + u64::from(entry.compressed);
    let gap = next
        .checked_sub(end)
        .ok_or_else(|| Problem::ambiguous("Overlapping ZIP data ranges."))?;
    let names = read_at(file, entry.offset + 30, variable)?;
    if &names[..name.len()] != name.as_bytes() {
        return Err(Problem::ambiguous(
            "Local and central ZIP filenames disagree.",
        ));
    }
    validate_extra(&names[name.len()..])?;
    if descriptor {
        if !matches!(gap, 12 | 16) {
            return Err(Problem::invalid("Malformed ZIP data descriptor length."));
        }
        let raw = read_at(file, end, gap as usize)?;
        if gap == 16 && u32_at(&raw, 0) != 0x08074b50 {
            return Err(Problem::invalid("Malformed ZIP descriptor signature."));
        }
        let fields = &raw[raw.len() - 12..];
        if expected
            .iter()
            .enumerate()
            .any(|(i, field)| u32_at(fields, i * 4) != *field)
        {
            return Err(Problem::ambiguous(
                "The ZIP descriptor contradicts its directory entry.",
            ));
        }
    } else if gap != 0 {
        return Err(Problem::ambiguous("Unindexed bytes between ZIP entries."));
    }
    entry.offset = content;
    Ok(())
}

impl Archive {
    pub(crate) fn open(path: &Path) -> Check<Self> {
        if !fs::symlink_metadata(path)?.is_file() {
            return Err(Problem::unsupported(
                "Expected a regular file, not a link, directory or device.",
            ));
        }
        let mut opts = OpenOptions::new();
        opts.read(true);
        #[cfg(unix)]
        {
            use std::os::unix::fs::OpenOptionsExt;
            opts.custom_flags(libc::O_NOFOLLOW | libc::O_NONBLOCK);
        }
        let mut file = opts.open(path)?;
        let metadata = file.metadata()?;
        if !metadata.is_file() {
            return Err(Problem::unsupported("Expected a regular file."));
        }
        let (count, boundary, bytes) = directory(&mut file, metadata.len())?;
        let mut cursor = bytes.as_slice();
        let mut ordered = Vec::with_capacity(count);
        for _ in 0..count {
            ordered.push(central_entry(&mut cursor)?);
        }
        if !cursor.is_empty() {
            return Err(Problem::ambiguous(
                "The ZIP entry count does not cover the directory.",
            ));
        }
        ordered.sort_unstable_by_key(|(_, entry)| entry.offset);
        if ordered.first().map_or(boundary, |(_, entry)| entry.offset) != 0 {
            return Err(Problem::ambiguous(
                "Archive prefix or missing first ZIP member.",
            ));
        }
        let mut entries = BTreeMap::new();
        let mut budget = MAX_DIRECTORY;
        let mut iter = ordered.into_iter().peekable();
        while let Some((name, mut entry)) = iter.next() {
            let next = iter.peek().map_or(boundary, |(_, entry)| entry.offset);
            validate_local(&mut file, &name, &mut entry, next, &mut budget)?;
            if entries.insert(name, entry).is_some() {
                return Err(Problem::ambiguous("Duplicate ZIP member name."));
            }
        }
        for name in entries.keys() {
            for (index, _) in name.match_indices('/') {
                if entries.contains_key(&name[..index]) {
                    return Err(Problem::ambiguous(
                        "A ZIP path is both a file and a directory.",
                    ));
                }
            }
        }
        Ok(Self {
            file,
            entries,
            remaining: MAX_METADATA_TOTAL,
        })
    }

    pub(crate) fn names(&self) -> impl ExactSizeIterator<Item = &str> {
        self.entries.keys().map(String::as_str)
    }

    pub(crate) fn contains(&self, name: &str) -> bool {
        self.entries.contains_key(name)
    }

    pub(crate) fn metadata(&mut self, name: &str) -> Check<Option<Vec<u8>>> {
        if !name.ends_with(".json") && name != "META-INF/MANIFEST.MF" {
            return Err(Problem::unsupported(
                "Only selected JSON and JAR metadata may be decoded.",
            ));
        }
        let Some(entry) = self.entries.get(name) else {
            return Ok(None);
        };
        let packed = entry.compressed as usize;
        let size = entry.original as usize;
        let cost = packed.max(size);
        if cost > MAX_METADATA || cost > self.remaining {
            return Err(Problem::limit(
                "Selected metadata exceeds 128 KiB per member or 512 KiB in total.",
            ));
        }
        self.remaining -= cost;
        let input = read_at(&mut self.file, entry.offset, packed)?;
        let output = if entry.method == 0 {
            input
        } else {
            // The extra byte exposes a false uncompressed length without growing the buffer.
            let mut bytes = vec![0; size + 1];
            let mut stream = Decompress::new(false);
            let status = stream
                .decompress(&input, &mut bytes, FlushDecompress::Finish)
                .map_err(|_| Problem::invalid("Invalid metadata DEFLATE stream."))?;
            if status != Status::StreamEnd
                || stream.total_in() != packed as u64
                || stream.total_out() != size as u64
            {
                return Err(Problem::invalid(
                    "Metadata stream ended early, contains trailing bytes or exceeds its declared length.",
                ));
            }
            bytes.truncate(size);
            bytes
        };
        if crc32fast::hash(&output) != entry.checksum {
            return Err(Problem::invalid("Metadata CRC-32 mismatch."));
        }
        Ok(Some(output))
    }
}
