// LeonOS compositor — Phase 3 skeleton.
//
// Derived from the Smithay `smallvil` example (Smithay v0.7.0, MIT licence).
// The upstream copyright and licence text are in compositor/NOTICE.md.
// LeonOS changes: type renamed to LeonCompositor, socket name printed for
// the CI smoke test, no automatic terminal spawn, optional --command.

#![allow(irrefutable_let_patterns)]

mod handlers;

mod grabs;
mod input;
mod state;
mod winit;

use smithay::reexports::{
    calloop::EventLoop,
    wayland_server::{Display, DisplayHandle},
};
pub use state::LeonCompositor;

pub struct CalloopData {
    state: LeonCompositor,
    display_handle: DisplayHandle,
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    if let Ok(env_filter) = tracing_subscriber::EnvFilter::try_from_default_env() {
        tracing_subscriber::fmt().with_env_filter(env_filter).init();
    } else {
        tracing_subscriber::fmt().init();
    }

    let mut event_loop: EventLoop<CalloopData> = EventLoop::try_new()?;

    let display: Display<LeonCompositor> = Display::new()?;
    let display_handle = display.handle();
    let state = LeonCompositor::new(&mut event_loop, display);

    // The socket name is chosen automatically (wayland-0, wayland-1, ...).
    // Print it in a stable, machine-readable form: the CI smoke test and the
    // session script both need it, and guessing from /run/user is fragile.
    println!("LEONOS_SOCKET={}", state.socket_name.to_string_lossy());
    tracing::info!(socket = %state.socket_name.to_string_lossy(), "wayland socket ready");

    let mut data = CalloopData {
        state,
        display_handle,
    };

    crate::winit::init_winit(&mut event_loop, &mut data)?;

    // Optional client to launch once the compositor is up (tests, debugging).
    // Nothing is spawned by default: the compositor starts no program that the
    // session did not ask for.
    let mut args = std::env::args().skip(1);
    while let Some(flag) = args.next() {
        match flag.as_str() {
            "-c" | "--command" => {
                if let Some(command) = args.next() {
                    match std::process::Command::new(&command).spawn() {
                        Ok(_) => tracing::info!(%command, "client spawned"),
                        Err(e) => tracing::warn!(%command, error = %e, "client spawn failed"),
                    }
                }
            }
            "--version" => {
                println!("leon-compositor {}", env!("CARGO_PKG_VERSION"));
                return Ok(());
            }
            other => tracing::warn!(arg = other, "unknown argument"),
        }
    }

    event_loop.run(None, &mut data, move |_| {
        // LeonOS compositor is running.
    })?;

    Ok(())
}
