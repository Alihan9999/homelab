# Homelab Hardware Specs

## CPU
- **Model:** AMD Ryzen 5 2600
- **Cores / Threads:** 6 cores / 12 threads
- **Base / Boost Clock:** 3.4 GHz / 3.9 GHz
- **TDP:** 65W
- **Socket:** AM4
- **L2 Cache:** 3 MB
- **L3 Cache:** 16 MB

## Motherboard
- **Chipset:** AMD X470
- **Socket:** AM4
- **Max RAM:** 64 GB
- **RAM Slots:** 4
- **RAM Support:** DDR4 (up to 2400 MHz JEDEC, higher via XMP)
- **SATA Ports:** 7 × SATA 6 Gb/s
- **PCIe Slots:** 2
- **USB Ports:** 6 total
- **Ethernet:** 1 × RJ45
- **Audio:** S/PDIF Optical out
- **Power Connector:** 24-pin ATX + 4-pin CPU

## RAM
- **Kit:** Ballistix Sport LT 16GB (2×8GB) DDR4
- **Speed:** 2666 MT/s (PC4-21300)
- **Configuration:** SR ×8, 288-Pin DIMM
- **Part Number:** BLS2K8G4D26BFSCK (White)
- **Slots Used:** 2 of 4 (2 free slots — expandable to 32 GB or 64 GB)

## GPU
- **Model:** AMD Radeon RX 480
- **VRAM:** 8 GB GDDR5
- **Memory Clock:** 8400 MHz
- **Interface:** PCIe
- **Display Output:** DisplayPort
- **Max Resolution:** 3840×2160
- **Fans:** 2

## Storage

### Drive 1 — 512 GB SSD (OS + k3s)
- **Capacity:** 512 GB
- **Interface:** SATA 6 Gb/s (Serial ATA-600)
- **Form Factor:** 2.5-inch SSD
- **Read Speed:** 560 MB/s
- **Write Speed:** ~520 MB/s
- **Cache:** 512 MB
- **Features:** Hardware Encryption, Shock Resistant, Dust Resistant
- **Role:** OS drive — Ubuntu root `/`, k3s data dir, Longhorn PV pool

### Drive 2 — 2 TB HDD (bulk / media storage)
- **Capacity:** 2 TB
- **Interface:** SATA 6 Gb/s
- **Form Factor:** 3.5-inch HDD
- **RPM:** 7200 RPM
- **Read Speed:** ~180 MB/s
- **Write Speed:** ~150–200 MB/s
- **Cache:** 64 MB
- **Avg Latency:** 2.86 ms
- **Role:** `/data/media` — Jellyfin library, Nextcloud files, backups

## PSU
- **Wattage:** 650W
- **Form Factor:** ATX Semi-Modular
- **Fan:** 135 mm
- **Input Voltage:** 220–240V AC
- **Main Connector:** 24-pin

## Capacity Notes
- 3 free SATA ports for additional drives (2 drives installed, 7 total)
- 2 free RAM slots (max 64 GB total)
- 1 free PCIe slot (could add NVMe via PCIe adapter or second NIC)
- RX 480 supports GPU passthrough via VFIO if ever splitting into VM guests

## Recommended Drive Layout
| Drive | Mount Point | Filesystem | Purpose |
|---|---|---|---|
| 512 GB SSD | `/` (50 GB) + `/var/lib/longhorn` (400 GB) | ext4 | OS + Longhorn PV pool |
| 2 TB HDD | `/data/media` | ext4 | Jellyfin library, Nextcloud files, backups |
