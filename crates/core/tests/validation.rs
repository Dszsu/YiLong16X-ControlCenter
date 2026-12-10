use yl16x_core::{BatteryHealthMode, CoreError, GpuMode, PerformanceMode, PowerLimits};

#[test]
fn power_limits_are_monotonic() {
    let limits = PowerLimits {
        spl: 65,
        sppt: 65,
        fppt: 85,
        tjmax: 95,
        tjmax_enabled: true,
    };
    assert!(limits.validate().is_ok());
}

#[test]
fn power_limits_reject_inversion() {
    let limits = PowerLimits {
        spl: 85,
        sppt: 65,
        fppt: 65,
        tjmax: 95,
        tjmax_enabled: false,
    };
    assert_eq!(limits.validate().unwrap_err(), CoreError::InvalidArgument);
}

#[test]
fn mode_codes_round_trip() {
    for code in 0..=5 {
        let mode = PerformanceMode::from_code(code).unwrap();
        assert_eq!(mode.code(), code);
    }
    assert!(PerformanceMode::from_code(6).is_none());
}

#[test]
fn battery_health_codes_round_trip() {
    for code in [0, 171, 118] {
        let mode = BatteryHealthMode::from_code(code).unwrap();
        assert_eq!(mode.code(), code);
    }
}

#[test]
fn gpu_mode_codes_match_ec_spec() {
    assert_eq!(GpuMode::Hybrid.code(), 0);
    assert_eq!(GpuMode::Discrete.code(), 1);
    assert_eq!(GpuMode::Integrated.code(), 3);
    assert_eq!(GpuMode::from_code(0), GpuMode::Hybrid);
    assert_eq!(GpuMode::from_code(1), GpuMode::Discrete);
    assert_eq!(GpuMode::from_code(3), GpuMode::Integrated);
}
