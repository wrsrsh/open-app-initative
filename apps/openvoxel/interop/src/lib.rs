//! Server session interoperability, independent of a game engine or JVM.
#![forbid(unsafe_code)]
pub mod legacy;
pub mod play_entry;
pub mod session;
pub mod transport;
pub mod versions;
pub mod wire;
