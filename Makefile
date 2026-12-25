.PHONY: check dry-build build switch boot fmt

HOST ?= laptop

check:
	nix flake check

dry-build:
	sudo nixos-rebuild dry-build --flake .\#$(HOST)

build:
	nix build .\#nixosConfigurations.$(HOST).config.system.build.toplevel

switch:
	sudo nixos-rebuild switch --flake .\#$(HOST)

boot:
	sudo nixos-rebuild boot --flake .\#$(HOST)

fmt:
	nix fmt
