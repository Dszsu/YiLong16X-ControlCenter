//! USB lighting frame model (BYD N16 MCU 340e:8002, Interface 1).

pub const LIGHT_FRAME_LEN: usize = 64;
pub const LIGHT_REPORT_ID: u8 = 0x06;
pub const LIGHT_INTERFACE_NUMBER: u8 = 1;
pub const LIGHT_VENDOR_ID: u16 = 0x340e;
pub const LIGHT_PRODUCT_ID: u16 = 0x8002;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum LightDevice {
    Control,
    Keyboard,
    Strip,
    Logo,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum DeviceCommand {
    Reset = 0,
    Save = 1,
    Info = 2,
    AutoClose = 3,
    /// Modern firmware (0x1700+) key lock operation:
    /// Params bit0 = win_lock, bit1 = fn_lock, bit2 = shutdown_battery_display
    KeyOperation = 4,
    WinBan = 5,
    WinEnable = 6,
    GetBrightness = 7,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum KeyboardCommand {
    Off = 0,
    On = 1,
    Always = 2,
    Breath = 3,
    GradualChange = 4,
    Flow = 5,
    Wave = 6,
    StarLight = 7,
    Ripples = 8,
    Snake = 9,
    Mark = 10,
    Radar = 11,
    Music = 12,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum StripCommand {
    Off = 0,
    On = 1,
    Always = 2,
    Breath = 3,
    GradualChange = 4,
    Flow = 5,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum LogoCommand {
    Off = 0,
    On = 1,
    Always = 2,
    Breath = 3,
    GradualChange = 4,
    Flow = 5,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum LightCommand {
    Device(DeviceCommand),
    Keyboard(KeyboardCommand),
    Strip(StripCommand),
    Logo(LogoCommand),
}

impl LightCommand {
    pub fn device(self) -> LightDevice {
        match self {
            Self::Device(_) => LightDevice::Control,
            Self::Keyboard(_) => LightDevice::Keyboard,
            Self::Strip(_) => LightDevice::Strip,
            Self::Logo(_) => LightDevice::Logo,
        }
    }

    pub fn command_index(self) -> u8 {
        match self {
            Self::Device(cmd) => cmd as u8,
            Self::Keyboard(cmd) => cmd as u8,
            Self::Strip(cmd) => cmd as u8,
            Self::Logo(cmd) => cmd as u8,
        }
    }

    pub fn command_byte(self) -> u8 {
        (self.device() as u8) << 4 | self.command_index()
    }
}

impl From<DeviceCommand> for LightCommand {
    fn from(value: DeviceCommand) -> Self {
        Self::Device(value)
    }
}

impl From<KeyboardCommand> for LightCommand {
    fn from(value: KeyboardCommand) -> Self {
        Self::Keyboard(value)
    }
}

impl From<StripCommand> for LightCommand {
    fn from(value: StripCommand) -> Self {
        Self::Strip(value)
    }
}

impl From<LogoCommand> for LightCommand {
    fn from(value: LogoCommand) -> Self {
        Self::Logo(value)
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct LightFrame {
    pub command: LightCommand,
    pub color_specify: bool,
    pub effect_dir: bool,
    pub key_specify: bool,
    pub pack_seq: u8,
    pub data: [u8; 56],
}

impl LightFrame {
    pub const fn new(command: LightCommand) -> Self {
        Self {
            command,
            color_specify: false,
            effect_dir: false,
            key_specify: false,
            pack_seq: 0x11,
            data: [0; 56],
        }
    }

    pub const fn with_color(mut self, red: u8, green: u8, blue: u8, brightness: u8) -> Self {
        self.color_specify = true;
        self.data[0] = red;
        self.data[1] = green;
        self.data[2] = blue;
        self.data[3] = brightness;
        self
    }

    pub const fn with_rgbl(
        mut self,
        red: u8,
        green: u8,
        blue: u8,
        brightness: u8,
        color_specify: bool,
    ) -> Self {
        self.color_specify = color_specify;
        self.data[0] = red;
        self.data[1] = green;
        self.data[2] = blue;
        self.data[3] = brightness;
        self
    }

    pub const fn with_effect_dir(mut self, direction: bool) -> Self {
        self.effect_dir = direction;
        self
    }

    /// Official `WriteWinAndFNlock` via `Device_Info.KeyOperation` (0x04).
    pub const fn key_operation(win_lock: bool, fn_lock: bool, shutdown_battery_level: bool) -> Self {
        Self {
            command: LightCommand::Device(DeviceCommand::KeyOperation),
            color_specify: win_lock,
            effect_dir: fn_lock,
            key_specify: shutdown_battery_level,
            pack_seq: 0x11,
            data: [0; 56],
        }
    }

    /// Official `SendKBSleepTime` via `Device_Info.AutoCloseLight` (0x03).
    /// `seconds`: 0 = never sleep; e.g. 2/6/180/360/1080 in official table.
    pub const fn auto_close_timeout(seconds: u16) -> Self {
        let mut data = [0u8; 56];
        let bytes = seconds.to_le_bytes();
        data[0] = bytes[0];
        data[1] = bytes[1];
        Self {
            command: LightCommand::Device(DeviceCommand::AutoClose),
            color_specify: false,
            effect_dir: false,
            key_specify: false,
            pack_seq: 0x00,
            data,
        }
    }

    pub fn encode(&self) -> [u8; LIGHT_FRAME_LEN] {
        let mut out = [0; LIGHT_FRAME_LEN];
        out[0] = LIGHT_REPORT_ID;
        out[1] = self.command.command_byte();
        out[2] = self.color_specify as u8
            | ((self.effect_dir as u8) << 1)
            | ((self.key_specify as u8) << 2);
        out[6] = self.pack_seq;
        out[7..63].copy_from_slice(&self.data);
        out[63] = checksum(&out);
        out
    }

    pub fn checksum(frame: &[u8; LIGHT_FRAME_LEN]) -> u8 {
        checksum(frame)
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct LightInfo {
    pub firmware_version: u16,
    pub enabled: bool,
    pub brightness_percent: u8,
    pub win_key_locked: bool,
    pub fn_key_locked: bool,
}

impl LightInfo {
    pub fn parse_response(response: &[u8; LIGHT_FRAME_LEN]) -> Self {
        Self {
            firmware_version: u16::from_le_bytes([response[1], response[2]]),
            enabled: response[3] & 0x01 != 0,
            brightness_percent: ((u16::from(response[4]) * 100 + 127) / 255) as u8,
            win_key_locked: response[5] & 0x01 != 0,
            fn_key_locked: response[5] & 0x02 != 0,
        }
    }
}

fn checksum(frame: &[u8; LIGHT_FRAME_LEN]) -> u8 {
    frame[1..63]
        .iter()
        .fold(0u8, |acc, byte| acc.wrapping_add(*byte))
}
