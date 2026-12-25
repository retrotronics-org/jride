#
# JR-IDE Project
# - (c) 2027 Alan Hightower
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <http://www.gnu.org/licenses/>.
#

# JR-IDE 1.0: the BIOSes of 2012-08-29 and 2012-11-12 and the DOS programs of
# 2017.  Needs Open Watcom 2 (wcc, wasm, wlink in PATH) and gcc.  The CPLDs in
# rtl/ are built with Atmel's WinCUPL.

WATCOM ?= /opt/owc2
export WATCOM

# 16-bit real mode DOS, 8086, small memory model
WCC_FLAGS = -bt=dos -0 -w1 -fpc -ms -i=$(WATCOM)/h -zpw -zc -ze -s -oh -os
WASM_FLAGS = -bt=dos -0 -wx -we -ms

all: bin/jride_bios_v10.bin bin/jride_bios_v11.bin bin/flash.exe bin/ide.exe \
	bin/rtc.com

%.obj: %.c
	wcc -q $(WCC_FLAGS) -fo=$@ $<

# 2012-08-29 and 2012-11-12
bios_v10.obj: bios.asm
	wasm -zq $(WASM_FLAGS) -fo=$@ $<

bios_v11.obj: bios.asm
	wasm -zq $(WASM_FLAGS) -dBIOS_20121112 -fo=$@ $<

.PRECIOUS: %.obj

flash.obj flash_api.obj ide.obj: flash_api.h
flash_api.obj ide.obj rtc.obj: jride.h

bin/%.exe: %.obj flash_api.obj
	WL_TARGET=bin/$* wlink @build/exe.lnk file { $^ }

bin/%.com: %.obj flash_api.obj
	WL_TARGET=bin/$* wlink @build/com.lnk file { $^ }

# 8 KB, the last byte makes the checksum
bin/jride_%.bin: %.obj bin/biossum
	wlink name $@ @build/bios.lnk file { $< }
	truncate -s 8192 $@
	./bin/biossum $@

bin/biossum: biossum.c
	gcc -Wall -o $@ $<

clean:
	rm -f *.obj *.err bin/*
