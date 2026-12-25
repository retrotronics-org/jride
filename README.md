# JR-IDE 1.0

IDE/ATA side-car expansion for the IBM PCjr: the BIOS, CPLD images and DOS
programs that came with the boards before BIOS 2.0. They are kept here for
everybody who stays with them. New work is in the later releases.

The files to download are on the
[release page](https://github.com/retrotronics-org/jride/releases/tag/1.0):

| File | What | Source |
|------|------|--------|
| `jride_bios_v10.bin` | BIOS of 2012-08-29, 8 KB, the one on most boards | `bios.asm` |
| `jride_bios_v11.bin` | BIOS of 2012-11-12, 8 KB | `bios.asm` |
| `flash.exe` | Reads, writes, verifies and erases the flash | `flash.c`, `flash_api.c` |
| `rtc.com` | Sets DOS from the clock or the clock from DOS, POST display on and off | `rtc.c` |
| `ide.exe` | Drive test. **`ide write` overwrites the first 20 sectors of the drive** | `ide.c` |
| `jride_main_v10.jed` | CPLD U4, ATF1508AS | `rtl/jride_main.pld` |
| `jride_rtcpost_v10.jed` | CPLD U6, ATF1504AS | `rtl/jride_rtcpost.pld` |

To write a BIOS: `flash write 0 jride_bios_v11.bin`. The programs show their
options when started without any (`rtc /?`).

## The two BIOS versions

2012-11-12 is a small update of 2012-08-29. The disk code (int 13h, IDE
access, drive detection and geometry) is the same, instruction for
instruction, so disks work the same with both and you can switch either way.
Only the startup, the boot menu and the messages changed:

| | 2012-08-29 | 2012-11-12 |
|---|---|---|
| Nothing to boot from | Stops at "No boot device available. Press F1 to retry" | Starts BASIC or the cartridge. The message only comes when a disk chosen in the boot menu fails |
| BASIC in the boot menu | Works only without an IDE drive. With one, the entry tries to boot a disk instead | Always starts BASIC or the cartridge |
| Name of that entry | "ROM BASIC" | "BASIC or Cartridge" |
| POST display | Stays on | Turned off at startup, with the activity points. `rtc /P` turns it on |
| Banner | "PC/XT IDE controller BIOS v0.11 2012-08-29", after the memory sizes | "PCjr jrIDE BIOS version 2012-11-12 (http://www.brutman.com/PCjr)" and "Based on XT-IDE BIOS v0.11", before the memory sizes |

## Building

`make`, with Open Watcom 2 and gcc on Linux. The BIOSes come out identical
to the released ones. The DOS programs don't, as the released ones were built with
an older compiler. The CPLD equations need Atmel's WinCUPL.

`bios.asm` was made from the BIOS images: the original source is not available.
It builds both; `BIOS_20121112` marks the differences. They are derived from the PC/XT IDE controller BIOS v0.11.

## License

JR-IDE is (c) 2027 Alan Hightower, Michael Brutman and Jeff Leyda (Hargle).

It is free software under the GNU General Public License, version 3 or (at
your option) any later version, without any warranty. The full text is in
`COPYING`.
