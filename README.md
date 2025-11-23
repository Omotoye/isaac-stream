# Isaac Sim DNAT Port Mapping Setup

This directory contains a script to transparently redirect Isaac Sim streaming traffic from default ports to external ports on a remote server using iptables DNAT rules.

## Overview

Isaac Sim uses two default ports for streaming:
- **TCP 49100** - Signaling channel
- **UDP 47998** - Media stream

When connecting to a remote Isaac Sim instance running in a container with port forwarding, you need to redirect traffic from these default ports to the external ports exposed by the server.

## Quick Start

```bash
cd ~/isaacstream
./setup_isaac_dnat.sh <SERVER_IP> <SIGNAL_TCP_EXTERNAL> <MEDIA_UDP_EXTERNAL>
```

### Example

If your remote server is at `95.253.220.115` with:
- External TCP port `58529` (mapped to container port 49100)
- External UDP port `58103` (mapped to container port 47998)

Run:
```bash
./setup_isaac_dnat.sh 95.253.220.115 58529 58103
```

## Usage

### Basic Commands

**Add DNAT rules:**
```bash
./setup_isaac_dnat.sh <SERVER_IP> <SIGNAL_TCP_EXTERNAL> <MEDIA_UDP_EXTERNAL>
```

**List current rules:**
```bash
./setup_isaac_dnat.sh --list
```

**Remove rules:**
```bash
./setup_isaac_dnat.sh <SERVER_IP> <SIGNAL_TCP_EXTERNAL> <MEDIA_UDP_EXTERNAL> --remove
```

**View help:**
```bash
./setup_isaac_dnat.sh --help
```

### Advanced Options

**Scope rules to current user only:**
```bash
./setup_isaac_dnat.sh <SERVER_IP> <TCP_PORT> <UDP_PORT> --user-only
```

This restricts the DNAT rules to only affect traffic from your user account.

## Testing the Connection

After setting up the rules, test the connection:

### 1. Test TCP Signaling Port
```bash
nc -vz <SERVER_IP> 49100
```

You should see a successful connection even though you're connecting to the default port 49100 (it will be transparently redirected to the external port).

### 2. Monitor UDP Traffic
Open a terminal and run:
```bash
sudo tcpdump -n udp and host <SERVER_IP>
```

Then run your Isaac Sim client. You should see UDP packets being sent to the external port (e.g., 58103) even though the client is using the default port (47998).

## Making Rules Persistent

By default, iptables rules are **not persistent** across reboots. To make them persistent:

### Option 1: Using iptables-persistent (Recommended)
```bash
sudo apt-get update
sudo apt-get install -y iptables-persistent
sudo netfilter-persistent save
```

### Option 2: Manual save
```bash
sudo iptables-save | sudo tee /etc/iptables/rules.v4
```

To restore on boot, add this to your startup (e.g., `/etc/rc.local` or systemd service):
```bash
sudo iptables-restore < /etc/iptables/rules.v4
```

## How It Works

The script creates two DNAT (Destination NAT) rules in the iptables OUTPUT chain:

```
Client Application → Default Port → DNAT Rule → External Port → Remote Server
   (local)             (49100/47998)                (58529/58103)    (container)
```

**Example iptables rules created:**
```
-A OUTPUT -d 95.253.220.115/32 -p tcp --dport 49100 -j DNAT --to-destination 95.253.220.115:58529
-A OUTPUT -d 95.253.220.115/32 -p udp --dport 47998 -j DNAT --to-destination 95.253.220.115:58103
```

These rules intercept **locally-originated** traffic to the default ports and transparently redirect them to the external ports.

## Troubleshooting

### Rules not working
1. Verify rules are installed:
   ```bash
   ./setup_isaac_dnat.sh --list
   ```

2. Check for conflicting rules:
   ```bash
   sudo iptables -t nat -L OUTPUT -n -v
   ```

3. Ensure you have the correct external ports (check with your server administrator)

### Permission denied
The script requires sudo privileges to modify iptables rules. Make sure your user has sudo access.

### Connection still fails
1. Verify the server is actually running and accessible:
   ```bash
   nc -vz <SERVER_IP> <EXTERNAL_TCP_PORT>
   ```

2. Check firewall rules on the server side

3. Verify container port mappings on the remote server

## Rollback

To remove the DNAT rules and restore normal routing:

```bash
./setup_isaac_dnat.sh <SERVER_IP> <SIGNAL_TCP_EXTERNAL> <MEDIA_UDP_EXTERNAL> --remove
```

Or manually:
```bash
sudo iptables -t nat -D OUTPUT -p tcp -d <SERVER_IP> --dport 49100 -j DNAT --to-destination <SERVER_IP>:<EXTERNAL_TCP>
sudo iptables -t nat -D OUTPUT -p udp -d <SERVER_IP> --dport 47998 -j DNAT --to-destination <SERVER_IP>:<EXTERNAL_UDP>
```

## Requirements

- Linux system with iptables
- sudo privileges
- `netcat` (nc) for testing (optional)
- `tcpdump` for traffic monitoring (optional)

## Files

- `setup_isaac_dnat.sh` - Main script for managing DNAT rules
- `README.md` - This documentation

## License

Free to use and modify as needed.

## Support

For issues or questions about:
- Isaac Sim streaming: Consult NVIDIA Isaac Sim documentation
- iptables: See `man iptables` or search online resources
- This script: Review the script comments or modify as needed
