# Private originals

Use [originals.py](../scripts/originals.py) on a trusted computer to find one native test run and check a recording or result archive. Only `restore` starts the AWS CLI. Listing and verification work offline with Python’s standard library.

Keep the private catalog, recordings and results outside version control. Treat the list of run IDs as private. Avoid shell tracing, shared logs and public destinations. All run IDs below are fictitious.

## Inspect the catalog

From the repository root, place the trusted catalog at `checkpoints/originals-manifest.json` or supply `--manifest PATH` before the command. Use Python 3.13 or the project’s Python environment.

```sh
python3 scripts/originals.py list --summary
python3 scripts/originals.py list
python3 scripts/originals.py list --run sample-01
```

The summary reports total files and bytes. The local list shows run ID, type and byte count. A run can have a `recording` (original MP4), a `result` (native test result ZIP) or both. Matching uses the entire run ID. There is no remote listing or automatic download.

## Verify an existing file offline

Use the catalog that accompanied the original. The local filename can differ from the stored name.

```sh
python3 scripts/originals.py verify sample-01 recording checkpoints/sample-01.mp4
python3 scripts/originals.py verify sample-01 result checkpoints/sample-01.xcresult.zip
```

The verifier checks the exact byte count and SHA-256 before opening a ZIP. It reads each regular ZIP member in chunks without extracting anything. If the archive includes `hashes.json`, each regular file other than that index must have exactly one matching relative path and SHA-256. Directory entries need no hashes. An older archive without the index still receives the outer checks and ZIP integrity checks. The command reports the missing index explicitly.

A successful check confirms agreement with the supplied catalog. Obtain that catalog through a trusted channel. Protect it separately from the files you check.

## Restore one original

Use an existing AWS CLI v2 session with read permission for the selected object. No credentials belong in this repository. The private catalog supplies the storage location and region. The following are separate examples. Run only the one you need.

```sh
python3 scripts/originals.py restore sample-01 recording --out checkpoints/sample-01.mp4
python3 scripts/originals.py restore sample-01 result --out checkpoints/sample-01.xcresult.zip
```

Choose a new filename in an existing private directory on a filesystem with hard links. Use a direct path without symlinks or `..` components. Allow space for the full item shown by `list`.

The command makes one `s3api get-object` call with checksum mode enabled. It stages the original bytes privately beside the destination and applies the same checks as `verify`. Only after success does it create the final file with owner-only access. Creation is atomic and fails if another file appears at the chosen path. A failed download or check leaves existing files untouched. The command has no cloud write, sharing, extraction or bulk retrieval operations.

The process exits with zero on success, one on a catalog, transfer or verification error, and two on invalid command syntax. Storage errors are intentionally brief to keep private details out of output.

## Test without storage access

```sh
python3 -B -m unittest discover -s scripts/tests -p test_originals.py -v
```

The tests create synthetic catalogs and files in temporary directories and replace the AWS process call with a local test double.
