# LeonOS installer (Phase 6)

`leon-install` is the backend. The UI (a QML prototype in `shell/qml`) writes
a JSON config and runs this tool with privileges. The backend does not ask
questions and does not use the network.

## Disk layout

| Partition | Size | Filesystem | Mount |
|---|---|---|---|
| 1 | 512 MiB | FAT32 (ESP) | `/boot/efi` |
| 2 | 1 GiB | ext4 | `/boot` |
| 3 | rest | LUKS2 → btrfs (`@`, `@home`) | `/`, `/home` |

`/boot` is outside LUKS on purpose: Debian GRUB cannot unlock LUKS2 with
Argon2id. The root volume is unlocked by the initramfs with the passphrase
or the recovery key. Kernel and initrd contain no user data; tamper
protection depends on Secure Boot, which is not integrated yet.

The installer writes the sysctl hardening file, locks the root account, puts
the new user in `sudo`, keeps SSH disabled and enables a serial getty for the
test environment.

## Config

The config file and the password file must be mode **0600**. The recovery
path must not exist yet.

```json
{
  "target": "/dev/vdb",
  "wipe": true,
  "hostname": "leonos",
  "rootfs": "/run/leonos-rootfs",
  "recovery_out": "/root/leonos-recovery.txt",
  "user": {
    "name": "leon",
    "full_name": "Leon User",
    "password_file": "/run/leon-password"
  }
}
```

`target` can be a block device or a disk image file. For an image file the
installer attaches it with `losetup` first and partitions through the loop
device, then rereads the partition table with `partprobe` (`parted` package).
Required host tools: `cryptsetup`, `sgdisk`, `mkfs.vfat`, `mkfs.ext4`,
`mkfs.btrfs`, `rsync`, `chroot`, `blkid`, `partprobe`. In containers without
udev, partition nodes are created from `/proc/partitions` when the kernel
has registered them but no `/dev` node exists yet.
`rootfs` is a prepared tree that already contains
the kernel, `cryptsetup-initramfs`, `initramfs-tools` and GRUB EFI packages.

## Safety checks

- root only;
- config and password file mode 0600;
- target at least 8 GiB, not mounted;
- existing signatures refuse to continue unless `wipe` is true;
- password never appears on a command line;
- recovery key written once, mode 0600, never printed.

## Run

```sh
sudo ./installer/leon-install --config /path/install.json --dry-run
sudo ./installer/leon-install --config /path/install.json
```

## Test

```sh
sudo bash tests/install-test.sh amd64 yes   # install + boot the installed disk
sudo bash tests/install-test.sh arm64 no    # install only
```

The test builds a Debian trixie rootfs with debootstrap in a container, installs
into a 10 GiB image, checks LUKS2, btrfs subvolumes, fstab, crypttab, account,
permissions, GRUB and the EFI binary, opens the volume with the password and
the recovery key, then boots the installed image in QEMU with OVMF and types
the passphrase on the serial console.

Known gaps: the live ISO does not run this UI yet, disk detection and the
privileged UI→backend bridge are not implemented, Secure Boot/TPM are not
integrated, and arm64 does not boot the installed disk in CI.
