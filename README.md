# bas2bbc

Bidirectional converter between ASCII BBC BASIC source code and BBC BASIC's tokenized binary format.

- **bas2bbc** -- converts plain-text `.bas` files to tokenized `.bbc` binaries
- **bbc2bas** -- converts tokenized `.bbc` binaries back to readable `.bas` source

The tokenization format is compatible with R.T. Russell's BBC BASIC (BBCSDL) and targets the [Agon Light](https://www.thebyteattic.com/p/agon.html) retro computer platform, though the tools work on any system.

## Building

### Host (macOS / Linux)

```
make
```

Produces `bas2bbc` and `bbc2bas` native binaries.

### ESP32 (Agon Light)

Requires the Xtensa or RISC-V ESP toolchain and the `esp32-mos` SDK in `../esp32-mos/`.

```
make esp32s3        # ESP32-S3 (Xtensa LX7)
make esp32p4        # ESP32-P4 (RISC-V)
make install        # Build both and copy .bin files to esp32-mos/data/
```

## Usage

```
./bas2bbc input.bas output.bbc
./bbc2bas input.bbc output.bas
```

## File format

The tokenized `.bbc` format stores each line as:

```
[length] [line_lo] [line_hi] [tokens...] [0x0D]
```

Lines are terminated by a single `0x0D` byte. The file ends with `[0x00] [0xFF] [0xFF]`.

## Source files

| File | Purpose |
|---|---|
| `bas2bbc.c` | ASCII to tokenized converter |
| `bbc2bas.c` | Tokenized to ASCII converter |
| `bbc_tokenize.c` | Tokenization engine (adapted from BBCSDL) |
| `bbc_detokenize.c` | Detokenization engine |
| `bbc_tokens.h` | Token definitions and keyword table |

## License

Based on tokenization code from [BBCSDL](https://github.com/rtrussell/BBCSDL) by R.T. Russell.
