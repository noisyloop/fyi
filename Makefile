.PHONY: iso iso-test preview clean

# fyi for PCs: the x86-64 live/install ISO, built with archiso in Docker -> out/fyi-x86_64.iso.
iso:
	docker run --rm --privileged -v "$(CURDIR)":/work archlinux:latest /work/distro/iso/build-iso.sh

# Linux + QEMU: boot the ISO, install it to a blank disk, boot that (screenshots in iso-test/).
# It installs with disk encryption; make iso-test ARGS=--plain installs without.
iso-test:
	scripts/iso-test.py out/fyi-x86_64.iso iso-test $(ARGS)

# Browser preview of the fyi desktop.
preview:
	xdg-open desktop/index.html

clean:
	rm -rf out iso-test
