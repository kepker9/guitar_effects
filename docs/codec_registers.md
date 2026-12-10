# WM8731 register settings (codec_initializer.sv)

AI-GENERATED (Claude, 2026-12-10). Values were checked against the register map
in the WM8731 datasheet. **Re-check each row yourselves before relying on it.**

Each write is a 16-bit control word: register address (7 bits) + data (9 bits).
On I2C that becomes byte 2 = `{addr[6:0], data[8]}` and byte 3 = `data[7:0]`.
Byte 1 = `0x34` (device address `0011010`, CSB = 0, plus W = 0).
*Check:* that CSB is tied low on the DE10-Standard (board schematic).

Matches the team's I2S modules: codec = master, I2S format, 16-bit, left = LRCK low,
MCLK = 12.288 MHz.

| # | Reg | Value | Bits set | Why |
|---|---|---|---|---|
| 0 | R15 Reset | `0x000` | — | Writing any value resets all registers to defaults |
| 1 | R6 Power down | `0x012` | MICPD (b1) = 1, OUTPD (b4) = 1; LINEINPD, ADCPD, DACPD, OSCPD, CLKOUTPD, POWEROFF = 0 | Power up line-in, ADC, DAC; mic off; outputs stay off until the end to avoid pops |
| 2 | R0 Left line-in | `0x117` | LINVOL = 10111 (0 dB), LINMUTE (b7) = 0, LRINBOTH (b8) = 1 | Unmute line-in at 0 dB; b8 copies the setting to the right channel (R1) |
| 3 | R2 Left headphone | `0x179` | LHPVOL = 1111001 (0 dB), LZCEN = 0, LRHPBOTH (b8) = 1 | Headphone out at 0 dB, copied to the right channel (R3) |
| 4 | R4 Analog path (digital) | `0x012` | MUTEMIC (b1) = 1, DACSEL (b4) = 1; INSEL = 0 (line), BYPASS = 0 | ADC input = line-in; output = DAC |
| 4 | R4 Analog path (**bypass test**) | `0x00A` | MUTEMIC (b1) = 1, BYPASS (b3) = 1; DACSEL = 0 | Line-in goes straight to the output, no ADC or DAC |
| 5 | R5 Digital path | `0x000` | ADCHPD = 0, DEEMP = 00, DACMU (b3) = 0 | DAC unmuted (default is muted); ADC high-pass filter on (removes DC) |
| 6 | R7 Interface format | `0x042` | FORMAT = 10 (I2S), IWL = 00 (16-bit), LRP = 0, LRSWAP = 0, MS (b6) = 1, BCLKINV = 0 | Codec is master (drives BCLK/LRCK); I2S, 16-bit, matching i2s_receiver/transmitter |
| 7 | R8 Sampling | `0x000` | USB/NORMAL = 0, BOSR = 0, SR = 0000, CLKIDIV2 = 0, CLKODIV2 = 0 | Normal mode, 256·fs: 12.288 MHz ÷ 256 = 48 kHz for both ADC and DAC |
| 8 | R9 Active | `0x001` | ACTIVE = 1 | Datasheet: set ACTIVE after the format and sampling registers |
| 9 | R6 Power down | `0x002` | MICPD = 1, everything else 0 | Turn the outputs on last |

`analog_bypass` input = 1 selects the bypass row for R4. Change it, then press reset.
