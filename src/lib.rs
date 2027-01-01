//! PengVIn wrapper for Tennis, Anyone? by JCdaLord: hands its scripts, sounds and animations to VISE.

use pengvin_mod::{Host, NativeMod, declare_mod};
use vise_bridge::ViseBridgeMod;

struct Tennis {
    bridge: ViseBridgeMod,
}

impl NativeMod for Tennis {
    fn init(host: Host) -> Result<Self, String> {
        Ok(Self {
            bridge: ViseBridgeMod::build(
                host,
                "tennis-anyone",
                None,
                None,
                Some("scripts"),
                Some("mods"),
            ),
        })
    }

    fn register(&self, _host: Host) -> Result<(), String> {
        self.bridge.register_bridge();
        Ok(())
    }

    fn shutdown(&self) {
        self.bridge.shutdown_bridge();
    }
}

declare_mod!(Tennis);
