//! Server session interoperability, independent of a game engine or JVM.
#![forbid(unsafe_code)]
pub mod wire;
pub mod transport;
pub mod session;
pub mod versions;
