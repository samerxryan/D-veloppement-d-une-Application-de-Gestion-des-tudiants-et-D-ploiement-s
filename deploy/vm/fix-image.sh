#!/bin/bash
# Build a 10 GB Ubuntu image with a consistent GPT (backup header at end of
# disk) and "noapic" on the kernel command line. Needed because Nova grows the
# flavor disk but does not repair the GPT, and QEMU/TCG (no KVM) panics with
# "IO-APIC + timer doesn't work" on the default Nehalem CPU model.
set -e

SRC=/opt/stack/data/glance/images/76d0511e-ddc9-45c5-bb7a-9485346bcfb1
RAW=/var/tmp/ubuntu2604.raw
QCOW=/var/tmp/ubuntu2604-gpt10g.qcow2

echo "==> convert qcow2 -> raw"
qemu-img convert -O raw "$SRC" "$RAW"

echo "==> grow to 10G + repair GPT"
truncate -s 10G "$RAW"
sgdisk -e "$RAW"

echo "==> patch grub.cfg + /etc/default/grub"
LOOP=$(losetup -Pf --show "$RAW")
mkdir -p /mnt/imgboot /mnt/imgroot
mount "${LOOP}p13" /mnt/imgboot
mount "${LOOP}p1" /mnt/imgroot

python3 - "$@" <<'PY'
import re
p = '/mnt/imgboot/grub/grub.cfg'
s = open(p).read()
def add_noapic(m):
    line = m.group(1).rstrip()
    return line if 'noapic' in line else line + ' noapic'
s = re.sub(r'^(\s*linux\s+.*)$', add_noapic, s, flags=re.M)
open(p, 'w').write(s)
PY

sed -i 's/^GRUB_CMDLINE_LINUX_DEFAULT=.*/GRUB_CMDLINE_LINUX_DEFAULT="quiet splash noapic"/' /mnt/imgroot/etc/default/grub
sed -i 's/^GRUB_CMDLINE_LINUX=.*/GRUB_CMDLINE_LINUX="noapic"/' /mnt/imgroot/etc/default/grub

echo "==> patched linux lines:"
grep -n '^[[:space:]]*linux' /mnt/imgboot/grub/grub.cfg | head -4 || true
grep -n '^GRUB_CMDLINE' /mnt/imgroot/etc/default/grub

umount /mnt/imgboot /mnt/imgroot
losetup -d "$LOOP"

echo "==> shrink back to qcow2 (10G virtual, compressed)"
rm -f "$QCOW"
qemu-img convert -O qcow2 -c "$RAW" "$QCOW"
qemu-img info "$QCOW" | head -6
ls -lh "$QCOW"
