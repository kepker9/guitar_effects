#!/usr/bin/env python3
"""
gen_conv.py
AI-GENERATED (Claude, 2026-12-11).

Writes, into ../mif/ relative to this script (i.e. <repo>/mif/):
  cab.hex            cabinet-style impulse response, sum|h| = 1 (never clips, ~-13.6 dB)
  cab_0db.hex        same IR, louder: gain at 1 kHz = 0 dB  (same level as clean)
  cab_6db.hex        +6 dB at 1 kHz
  cab_9db.hex        +9 dB at 1 kHz  (near the limit: largest coefficient ~0.88)
                     Louder versions can clip on loud input; the saturation stage
                     catches it. Above ~+10 dB the coefficients themselves would
                     exceed Q1.15 and be clamped, distorting the IR.
  conv_rand_h/x/y    test vectors, normal IR      (for tb/tb_convolve.sv)
  conv_hot_h/x/y     test vectors, IR 8x too loud (exercises saturation)

All files: one 16-bit two's-complement hex word per line (Q1.15).

Reference model = exactly the hardware's arithmetic:
  acc = sum_{k=0}^{N-1} h[k] * x[n-k]      (integer, no rounding)
  y   = saturate(acc >> 15)                (Python >> on ints = arithmetic shift)
x[n] = 0 for n < 0 (the RAM starts at zero).

Run from the repo root:  python3 scripts/gen_conv.py
Pure Python, no numpy needed.
"""
import math
import os
import random

N = 512                 # taps = ROM depth (2**ADDR_WIDTH)
FS = 48_000             # sample rate (Hz)
NUM_SAMPLES = 1500      # test-vector length

MIF_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mif")


def to_q15(values, scale):
    """Scale floats by `scale`, convert to Q1.15 ints, clamp (+1.0 is not representable)."""
    return [max(-32768, min(32767, int(round(v * scale * 32768)))) for v in values]


def sat16(v):
    return max(-32768, min(32767, v))


def write_hex(name, values, pad_to=None):
    if pad_to is not None:
        values = values + [0] * (pad_to - len(values))
    path = os.path.join(MIF_DIR, name)
    with open(path, "w") as f:
        f.write("\n".join(f"{v & 0xFFFF:04X}" for v in values) + "\n")
    print(f"wrote {path} ({len(values)} lines)")


def reference(h, x):
    """Bit-exact model of convolve.sv."""
    hist = [0] * len(h)
    y = []
    for xn in x:
        hist = [xn] + hist[:-1]
        acc = sum(hk * xk for hk, xk in zip(h, hist))
        y.append(sat16(acc >> 15))
    return y


# ---------------------------------------------------------------------------
# Cabinet-style IR: band-pass ~80 Hz .. 5 kHz (windowed sinc) plus a few short
# decaying reflections, like a speaker in a small cabinet.
# ---------------------------------------------------------------------------
def windowed_sinc_lowpass(fc, taps):
    m = taps - 1
    out = []
    for n in range(taps):
        t = n - m / 2
        s = 2 * fc / FS if t == 0 else math.sin(2 * math.pi * fc / FS * t) / (math.pi * t)
        w = 0.42 - 0.5 * math.cos(2 * math.pi * n / m) + 0.08 * math.cos(4 * math.pi * n / m)  # Blackman
        out.append(s * w)
    return out


def cabinet_ir():
    taps = 255
    lp_hi = windowed_sinc_lowpass(5000, taps)     # passes < 5 kHz
    lp_lo = windowed_sinc_lowpass(80, taps)       # passes < 80 Hz
    bp = [a - b for a, b in zip(lp_hi, lp_lo)]    # band-pass = difference
    h = [0.0] * N
    for delay, gain in ((0, 1.0), (72, 0.30), (149, -0.15), (240, 0.07)):  # 0, 1.5, 3.1, 5.0 ms
        for i, v in enumerate(bp):
            if delay + i < N:
                h[delay + i] += gain * v
    return h


def main():
    os.makedirs(MIF_DIR, exist_ok=True)

    # ---- board IR ----
    h = cabinet_ir()
    sum_abs = sum(abs(v) for v in h)
    h_q = to_q15(h, 1.0 / sum_abs)                # sum|h| <= 1 -> output can never clip
    write_hex("cab.hex", h_q, pad_to=N)
    # gain at 1 kHz, to show how loud the cabinet will be vs. passthrough
    re = sum(v * math.cos(2 * math.pi * 1000 * k / FS) for k, v in enumerate(h_q)) / 32768
    im = sum(v * math.sin(2 * math.pi * 1000 * k / FS) for k, v in enumerate(h_q)) / 32768
    print(f"cab.hex: sum|h| = 1 after scaling, gain at 1 kHz = {math.hypot(re, im):.3f} "
          f"({20 * math.log10(math.hypot(re, im)):.1f} dB)")

    # ---- louder variants, scaled to a target gain at 1 kHz ----
    base_gain = math.hypot(re, im)
    for db in (0, 6, 9):
        target = 10 ** (db / 20)
        scale = target / base_gain / sum_abs
        peak = max(abs(v) for v in h) * scale * 32768
        assert peak <= 32767, f"+{db} dB would clamp coefficients (peak {peak:.0f})"
        write_hex(f"cab_{db}db.hex", to_q15(h, scale), pad_to=N)
        print(f"cab_{db}db.hex: gain at 1 kHz = {target:.2f}, largest coefficient = {peak / 32768:.2f}")

    # ---- test vectors ----
    random.seed(1)
    for name, scale in (("rand", 1.0), ("hot", 8.0)):
        raw = [random.uniform(-1, 1) * random.random() ** 3 for _ in range(N)]
        s = sum(abs(v) for v in raw)
        h_t = to_q15(raw, scale / s)
        x = [random.randint(-32768, 32767) for _ in range(NUM_SAMPLES)]
        y = reference(h_t, x)
        write_hex(f"conv_{name}_h.hex", h_t, pad_to=N)
        write_hex(f"conv_{name}_x.hex", x)
        write_hex(f"conv_{name}_y.hex", y)
        n_sat = sum(1 for v in y if v in (32767, -32768))
        print(f"conv_{name}: {n_sat} saturated outputs")


if __name__ == "__main__":
    main()
