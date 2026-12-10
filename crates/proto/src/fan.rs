//! Fan curve wire model.

pub const FAN_STEPS: usize = 10;
pub const EC_PORT_MAILBOX: u16 = 0x0300;
pub const EC_PORT_INDEX: u16 = 0x0302;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct FanStep {
    pub cpu_speed: u8,
    pub gpu_speed: u8,
    pub cpu_down: u8,
    pub cpu_up: u8,
    pub gpu_down: u8,
    pub gpu_up: u8,
}

impl FanStep {
    pub const fn new(
        cpu_speed: u8,
        gpu_speed: u8,
        cpu_down: u8,
        cpu_up: u8,
        gpu_down: u8,
        gpu_up: u8,
    ) -> Self {
        Self {
            cpu_speed,
            gpu_speed,
            cpu_down,
            cpu_up,
            gpu_down,
            gpu_up,
        }
    }

    pub fn to_bytes(self) -> [u8; 9] {
        [
            self.cpu_speed,
            self.gpu_speed,
            0,
            self.cpu_down,
            self.cpu_up,
            self.gpu_down,
            self.gpu_up,
            0,
            0,
        ]
    }

    pub fn from_bytes(bytes: &[u8]) -> Option<Self> {
        if bytes.len() != 9 {
            return None;
        }
        Some(Self {
            cpu_speed: bytes[0],
            gpu_speed: bytes[1],
            cpu_down: bytes[3],
            cpu_up: bytes[4],
            gpu_down: bytes[5],
            gpu_up: bytes[6],
        })
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct FanTable {
    pub steps: [FanStep; FAN_STEPS],
}

impl Default for FanTable {
    fn default() -> Self {
        Self {
            steps: [FanStep::new(0, 0, 0, 0, 0, 0); FAN_STEPS],
        }
    }
}

impl FanTable {
    pub fn from_flat(bytes: &[u8]) -> Option<Self> {
        if bytes.len() != FAN_STEPS * 9 {
            return None;
        }
        let mut steps = [FanStep::new(0, 0, 0, 0, 0, 0); FAN_STEPS];
        for (idx, step) in steps.iter_mut().enumerate() {
            *step = FanStep::from_bytes(&bytes[idx * 9..idx * 9 + 9])?;
        }
        Some(Self { steps })
    }

    pub fn to_flat(&self) -> [u8; FAN_STEPS * 9] {
        let mut out = [0; FAN_STEPS * 9];
        for (idx, step) in self.steps.iter().enumerate() {
            out[idx * 9..idx * 9 + 9].copy_from_slice(&step.to_bytes());
        }
        out
    }

    pub fn speed_percent(raw: u8, max_rpm: u16) -> u8 {
        if max_rpm == 0 {
            return 0;
        }
        let value = (u32::from(raw) * 10_000 + u32::from(max_rpm) / 2) / u32::from(max_rpm);
        value.min(100) as u8
    }

    pub fn raw_speed(percent: u8, max_rpm: u16) -> u8 {
        if max_rpm == 0 {
            return 0;
        }
        let value = (u32::from(percent) * u32::from(max_rpm) + 5_000) / 10_000;
        value.min(255) as u8
    }
}
