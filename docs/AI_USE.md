# AI-use log

AI-GENERATED template (Claude, 2026-12-07). Required by the assignment: every
AI-generated part must be marked in code comments and listed in the report.

| Date | File / section | Tool | What was generated or advised | Reviewed / modified by |
|---|---|---|---|---|
| 2026-12-07 | `README.md`, `.gitignore`, `.gitattributes`, `docs/*.md` templates | Claude | Repository scaffolding | |
| 2026-12-10 | `rtl/i2c_master.sv` (whole module) | Claude | Temporary working I2C master (quarter-period tick + FSM); team plans to replace with own design | |
| 2026-12-10 | `rtl/codec_initializer.sv` (whole module, incl. register values) | Claude | Register-write sequencer + WM8731 settings table, with analog-bypass test mode | |
| 2026-12-10 | `tb/tb_codec_init.sv` | Claude | Testbench with fake WM8731 on open-drain bus | |
| 2026-12-10 | `docs/codec_registers.md` | Claude | Bit-by-bit register settings with reasons | |
| 2026-12-10 | `rtl/test_tone.sv` | Claude | Debug 440 Hz square-wave generator for testing the output path | |
| 2026-12-11 | `tb/tb_i2s_transmitter.sv` | Claude | Transmitter testbench with model codec; sweeps clock offsets; shows the LRCK-timing bug in the old version and passes the fixed version | |
