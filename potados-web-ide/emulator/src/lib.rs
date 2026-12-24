//! Clock-stepped Minecraft POTADOS machine. Addresses count 16-bit words.
use half::f16;
use std::cell::RefCell;

#[derive(Default)]
struct Devices {
    keyboard: u16,
    mouse: u16,
    x_mask: u64,
    y_mask: u32,
    draw: [u64; 32],
    visible: [u64; 32],
    ascii: [u8; 32],
}

impl Devices {
    fn write(&mut self, port: u16, value: u16) {
        match port {
            0x0c => self.x_mask = 1 << (value & 63),
            0x0d => self.y_mask = 1 << (value & 31),
            0x0e => {
                if value & 1 != 0 {
                    // Hardware X=0 is on the right. Canvas bit 0 is on the left.
                    let columns = self.x_mask.reverse_bits();
                    for (y, row) in self.draw.iter_mut().enumerate() {
                        if self.y_mask & (1 << y) != 0 {
                            *row |= columns;
                        }
                    }
                }
                if value & 2 != 0 {
                    self.draw.fill(0);
                }
                if value & 4 != 0 {
                    self.visible = self.draw;
                }
            }
            0x0f..=0x10 => {
                let shift = 16 * (port - 0x0f);
                self.y_mask = (self.y_mask & !(0xffff << shift)) | ((value as u32) << shift);
            }
            0x11..=0x14 => {
                let shift = 16 * (port - 0x11);
                self.x_mask = (self.x_mask & !(0xffff << shift)) | ((value as u64) << shift);
            }
            0x20..=0x3f => self.ascii[(port - 0x20) as usize] = value as u8,
            _ => {}
        }
    }
}

// One-hot control-unit latches. Both clear in instruction decode.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
#[repr(u8)]
enum JumpState {
    Decode = 0,
    Take = 1,
    Skip = 2,
}

#[derive(PartialEq, Eq, Debug)]
#[repr(u8)]
pub enum Tick {
    Instruction,
    WillTake,
    WillSkip,
    Take,
    Skip,
}

struct Cpu {
    jump_state: JumpState,
    rom: Vec<u16>,
    ram: Vec<u16>,
    regs: [u16; 8],
    pc: u16,
    halt: Option<u16>,
    devices: Devices,
}

impl Default for Cpu {
    fn default() -> Self {
        Self {
            jump_state: JumpState::Decode,
            rom: vec![0; 65536],
            ram: vec![0; 2048],
            regs: [0; 8],
            pc: 0,
            halt: None,
            devices: Devices::default(),
        }
    }
}

fn compare(function: u16, a: u16, b: u16) -> bool {
    match function {
        2 => (a as i16) < b as i16,
        3 => (a as i16) >= b as i16,
        4 => a != b,
        5 => a == b,
        6 => a >= b,
        7 => a < b,
        _ => false,
    }
}

fn float_op(function: u16, a: u16, b: u16) -> u16 {
    let x = f16::from_bits(a).to_f32();
    let y = f16::from_bits(b).to_f32();
    let result = match function {
        1 => x + y,
        2 => x - y,
        3 => x * y,
        4 => x / y,
        5 => a as i16 as f32,
        6 => return x as i16 as u16,
        7 => return x as u16,
        _ => return 0,
    };
    f16::from_f32(result).to_bits()
}

impl Cpu {
    fn load(&self, address: u16) -> u16 {
        match address {
            4 => self.devices.keyboard,
            5 => self.devices.mouse,
            0x800..=0xfff => self.ram[(address - 0x800) as usize],
            _ => 0,
        }
    }

    fn store(&mut self, address: u16, value: u16) {
        match address {
            0..=0x7ff => self.devices.write(address, value),
            0x800..=0xfff => self.ram[(address - 0x800) as usize] = value,
            _ => {}
        }
    }

    fn fetch(&mut self) -> u16 {
        let w = self.rom[self.pc as usize];
        self.pc = self.pc.wrapping_add(1);
        w
    }

    fn step(&mut self) -> Tick {
        if self.halt.is_some() {
            return Tick::Instruction;
        }
        let state = std::mem::replace(&mut self.jump_state, JumpState::Decode);
        if state != JumpState::Decode {
            let target = self.fetch().reverse_bits();
            return if state == JumpState::Take {
                self.pc = target;
                Tick::Take
            } else {
                Tick::Skip
            };
        }
        let mut event = Tick::Instruction;
        let word = self.fetch();
        let op = word >> 12;
        let function = (word >> 6) & 7;
        let dst = ((word >> 9) & 7) as usize;
        let low = (word & 7) as usize;
        let a = self.regs[low];
        let b = self.regs[((word >> 3) & 7) as usize];
        let imm = (word.reverse_bits() >> 4) as u8;
        let signed8 = imm as i8 as u16;
        let signed6 = ((imm << 2) as i8 >> 2) as u16;
        match op {
            0 => {
                self.regs[dst] = match function {
                    1 => a.wrapping_add(b),
                    2 => a.wrapping_sub(b),
                    3 => a & b,
                    4 => a | b,
                    5 => a ^ b,
                    6 => !b,
                    7 => (a & 255) * (b & 255),
                    _ => self.regs[dst],
                }
            }
            1 => self.regs[dst] = compare(function, a, b) as u16,
            2 | 3 => {
                let shift = imm & 15;
                self.regs[low] = match (op, function & 3) {
                    (2, 1) => b >> shift,
                    (3, 1) => ((b as i16) >> shift) as u16,
                    (_, 2) => b << shift,
                    _ => a,
                }
            }
            4 => self.regs[low] = a.wrapping_add(signed8),
            5 => {
                self.regs[low] = if word & 8 == 0 {
                    signed8
                } else {
                    (imm as u16) << 8
                }
            }
            6 => self.regs[low] = self.load(b.wrapping_add(signed6)),
            7 => self.store(b.wrapping_add(signed6), a),
            8 => self.regs[low] = self.load(self.regs[1].wrapping_add(signed8)),
            9 => self.store(self.regs[1].wrapping_add(signed8), a),
            10 | 11 => {
                if op == 11 && function == 2 {
                    self.regs[dst] = self.pc.wrapping_add(1);
                }
                let taken = op == 11 || compare(function, a, b);
                self.jump_state = if taken {
                    JumpState::Take
                } else {
                    JumpState::Skip
                };
                if op == 10 {
                    event = if taken {
                        Tick::WillTake
                    } else {
                        Tick::WillSkip
                    };
                }
            }
            12 if function == 1 => {
                self.store(self.regs[1], a);
                self.regs[1] = self.regs[1].wrapping_add(1);
            }
            12 if function == 2 => {
                self.regs[1] = self.regs[1].wrapping_sub(1);
                self.regs[dst] = self.load(self.regs[1]);
            }
            13 => {
                if function == 2 {
                    self.regs[dst] = self.pc.wrapping_add(1);
                }
                self.pc = a;
            }
            14 => self.regs[dst] = float_op(function, a, b),
            15 => self.halt = Some(word & 7),
            _ => {}
        }
        self.regs[0] = 0;
        event
    }
}

// Each browser machine instantiates its own Wasm module and linear memory.
thread_local! { static CPU: RefCell<Cpu> = RefCell::new(Cpu::default()); }

#[no_mangle]
pub extern "C" fn step() -> Tick {
    CPU.with_borrow_mut(Cpu::step)
}

#[no_mangle]
pub extern "C" fn reset() {
    CPU.with_borrow_mut(|cpu| {
        cpu.ram.fill(0);
        cpu.regs.fill(0);
        cpu.pc = 0;
        cpu.halt = None;
        cpu.jump_state = JumpState::Decode;
        cpu.devices = Devices::default();
    })
}

#[no_mangle]
pub extern "C" fn keyboard(ascii: u16) {
    CPU.with_borrow_mut(|cpu| cpu.devices.keyboard = ascii & 127);
}
#[no_mangle]
pub extern "C" fn mouse(bits: u16) {
    CPU.with_borrow_mut(|cpu| cpu.devices.mouse = bits & 15);
}
#[no_mangle]
pub extern "C" fn pc() -> u16 {
    CPU.with_borrow(|cpu| cpu.pc)
}
#[no_mangle]
pub extern "C" fn jump_state() -> u8 {
    CPU.with_borrow(|cpu| cpu.jump_state as u8)
}

#[no_mangle]
pub extern "C" fn halted() -> i32 {
    CPU.with_borrow(|cpu| cpu.halt.map_or(-1, i32::from))
}
#[no_mangle]
pub extern "C" fn rom() -> *mut u16 {
    CPU.with_borrow_mut(|cpu| cpu.rom.as_mut_ptr())
}
#[no_mangle]
pub extern "C" fn ram() -> *const u16 {
    CPU.with_borrow(|cpu| cpu.ram.as_ptr())
}
#[no_mangle]
pub extern "C" fn registers() -> *const u16 {
    CPU.with_borrow(|cpu| cpu.regs.as_ptr())
}
#[no_mangle]
pub extern "C" fn screen() -> *const u64 {
    CPU.with_borrow(|cpu| cpu.devices.visible.as_ptr())
}
#[no_mangle]
pub extern "C" fn ascii() -> *const u8 {
    CPU.with_borrow(|cpu| cpu.devices.ascii.as_ptr())
}

#[no_mangle]
pub extern "C" fn resume() {
    CPU.with_borrow_mut(|cpu| {
        if cpu.halt == Some(5) {
            cpu.halt = None;
        }
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn conditional_branches_latch_decision_until_next_tick() {
        for (r2, expected_state, first, second, target) in [
            (0, JumpState::Take, Tick::WillTake, Tick::Take, 0x8123),
            (1, JumpState::Skip, Tick::WillSkip, Tick::Skip, 2),
        ] {
            let mut cpu = Cpu::default();
            cpu.regs[2] = r2;
            cpu.rom[0] = 0xa142; // JE R2, R0
            cpu.rom[1] = 0x8123_u16.reverse_bits();
            assert_eq!(cpu.step(), first);
            assert_eq!((cpu.pc, cpu.jump_state), (1, expected_state));
            cpu.regs[2] ^= 1;
            assert_eq!(cpu.step(), second);
            assert_eq!((cpu.pc, cpu.jump_state), (target, JumpState::Decode));
        }
    }

    #[test]
    fn direct_call_takes_two_ticks_across_rom_boundary() {
        let mut cpu = Cpu {
            pc: u16::MAX,
            ..Cpu::default()
        };
        cpu.rom[65535] = 0xbe80; // JAL R7
        cpu.rom[0] = 0x7654_u16.reverse_bits();
        assert_eq!(cpu.step(), Tick::Instruction);
        assert_eq!(
            (cpu.pc, cpu.regs[7], cpu.jump_state),
            (0, 1, JumpState::Take)
        );
        assert_eq!(cpu.step(), Tick::Take);
        assert_eq!(cpu.pc, 0x7654);
    }

    #[test]
    fn coordinates_match_mask_bits_across_all_banks() {
        for x in 0..64 {
            let y = x % 32;
            let mut d = Devices::default();
            d.write(0x11 + x / 16, 1 << (x % 16));
            d.write(0x0f + y / 16, 1 << (y % 16));
            d.write(0x0e, 1);
            let mut expected = [0u64; 32];
            expected[y as usize] = 1 << (63 - x);
            assert_eq!(d.draw, expected);
            d.write(0x0e, 2);
            d.write(0x0c, 63 - x);
            d.write(0x0d, 31 - y);
            d.write(0x0e, 1);
            expected.reverse();
            expected[(31 - y) as usize] = 1 << x;
            assert_eq!(d.draw, expected);
        }
    }

    #[test]
    fn mapped_devices_and_ram_boundaries() {
        let mut cpu = Cpu::default();
        cpu.devices.keyboard = 65;
        cpu.devices.mouse = 9;
        assert_eq!((cpu.load(4), cpu.load(5)), (65, 9));
        for address in [0x800, 0xfff, 0x1000, 0x7ff] {
            cpu.store(address, address);
        }
        assert_eq!((cpu.load(0x800), cpu.load(0xfff)), (0x800, 0xfff));
        assert_eq!((cpu.load(0x1000), cpu.load(0x7ff)), (0, 0));
        cpu.store(0x3f, 65);
        assert_eq!(cpu.devices.ascii[31], 65);
        cpu.store(0x11, 3);
        cpu.store(0x14, 0x8000);
        cpu.store(0x10, 0x8001);
        cpu.store(0xe, 1);
        assert_eq!(cpu.devices.visible, [0; 32]);
        cpu.store(0xe, 4);
        for y in 0..32 {
            let row = if y == 16 || y == 31 { 3 << 62 | 1 } else { 0 };
            assert_eq!(cpu.devices.visible[y], row);
        }
        cpu.store(0xe, 2);
        cpu.store(0xc, 48);
        cpu.store(0xd, 23);
        cpu.store(0xe, 1);
        assert_ne!(cpu.devices.visible, cpu.devices.draw);
        cpu.store(0xe, 4);
        assert_eq!(cpu.devices.visible[23], 1 << 15);
        assert_eq!(cpu.devices.visible[31], 0);
    }
}
