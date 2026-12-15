//! Fixed-size script reads only. No peer-supplied length can allocate a buffer.

use std::{
    io::{self, Read, Write},
    net::{IpAddr, SocketAddr, TcpListener, TcpStream},
    process::Child,
    thread,
    time::{Duration, Instant},
};

use super::{check, invalid};

pub fn remaining(deadline: Instant) -> io::Result<Duration> {
    deadline
        .checked_duration_since(Instant::now())
        .filter(|d| !d.is_zero())
        .ok_or_else(|| io::Error::new(io::ErrorKind::TimedOut, "fixture deadline"))
}

pub struct Listener {
    socket: TcpListener,
    pub addr: SocketAddr,
    pub accepted: usize,
}

impl Listener {
    pub fn bind(host: IpAddr) -> io::Result<Self> {
        check(
            super::HOSTS.contains(&host),
            "expected a numeric loopback address",
        )?;
        let socket = TcpListener::bind((host, 0))?;
        socket.set_nonblocking(true)?;
        let addr = socket.local_addr()?;
        check(addr.ip() == host && addr.port() != 0, "unexpected listener")?;
        Ok(Self {
            socket,
            addr,
            accepted: 0,
        })
    }

    pub fn accept(&mut self, child: &mut Child, deadline: Instant) -> io::Result<Link> {
        let addr = self.addr;
        loop {
            remaining(deadline)?;
            match self.socket.accept() {
                Ok((socket, remote)) => {
                    check(
                        remote.ip() == addr.ip() && addr.ip().is_loopback(),
                        "unexpected peer",
                    )?;
                    socket.set_nonblocking(false)?;
                    socket.set_nodelay(true)?;
                    self.accepted += 1;
                    return Ok(Link {
                        socket,
                        addr,
                        deadline,
                    });
                }
                Err(e) if e.kind() == io::ErrorKind::WouldBlock => {
                    check(
                        child.try_wait()?.is_none(),
                        "client exited before connecting",
                    )?;
                    thread::sleep(Duration::from_micros(250));
                }
                Err(e) => return Err(e),
            }
        }
    }

    pub fn check_done(&self) -> io::Result<()> {
        check(
            self.socket
                .accept()
                .is_err_and(|e| e.kind() == io::ErrorKind::WouldBlock),
            "unexpected extra connection",
        )
    }
}

pub struct Link {
    socket: TcpStream,
    pub addr: SocketAddr,
    deadline: Instant,
}

impl Link {
    pub fn receive<const N: usize>(&mut self) -> io::Result<[u8; N]> {
        let mut bytes = [0; N];
        self.read_exact(&mut bytes)?;
        Ok(bytes)
    }

    pub fn expect(&mut self, mut fixed: &[u8]) -> io::Result<()> {
        let mut buf = [0; 128];
        while !fixed.is_empty() {
            let len = fixed.len().min(buf.len());
            self.read_exact(&mut buf[..len])?;
            if buf[..len] != fixed[..len] {
                return Err(invalid(
                    "client request or reply differs from the wire vector",
                ));
            }
            fixed = &fixed[len..];
        }
        Ok(())
    }

    pub fn eof(&mut self) -> io::Result<()> {
        check(
            self.read(&mut [0])? == 0,
            "unexpected bytes after final packet",
        )
    }
}

impl Read for Link {
    fn read(&mut self, buf: &mut [u8]) -> io::Result<usize> {
        self.socket
            .set_read_timeout(Some(remaining(self.deadline)?))?;
        self.socket.read(buf)
    }
}

impl Write for Link {
    fn write(&mut self, buf: &[u8]) -> io::Result<usize> {
        self.socket
            .set_write_timeout(Some(remaining(self.deadline)?))?;
        self.socket.write(buf)
    }

    fn flush(&mut self) -> io::Result<()> {
        self.socket.flush()
    }
}
