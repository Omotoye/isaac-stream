#!/bin/bash
#
# setup_isaac_dnat.sh
# Sets up DNAT rules to redirect locally-originated traffic to Isaac Sim external ports
#
# Usage:
#   ./setup_isaac_dnat.sh <SERVER_IP> <SIGNAL_TCP_EXTERNAL> <MEDIA_UDP_EXTERNAL>
#
# Example:
#   ./setup_isaac_dnat.sh 95.253.220.115 58529 58103
#

set -euo pipefail

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Default Isaac Sim ports
SIGNAL_TCP_DEFAULT=49100
MEDIA_UDP_DEFAULT=47998

# Function to print colored messages
print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

print_info() {
    echo -e "${YELLOW}ℹ${NC} $1"
}

# Function to show usage
usage() {
    cat << EOF
Usage: $0 <SERVER_IP> <SIGNAL_TCP_EXTERNAL> <MEDIA_UDP_EXTERNAL>

Arguments:
  SERVER_IP              The remote server IP address
  SIGNAL_TCP_EXTERNAL    External TCP port (maps to default $SIGNAL_TCP_DEFAULT)
  MEDIA_UDP_EXTERNAL     External UDP port (maps to default $MEDIA_UDP_DEFAULT)

Example:
  $0 95.253.220.115 58529 58103

Options:
  -h, --help            Show this help message
  -r, --remove          Remove existing rules for the specified server
  -u, --user-only       Scope rules to current user only
  -l, --list            List current DNAT rules

Description:
  This script adds iptables DNAT rules to transparently redirect Isaac Sim
  traffic from default ports to external ports on a remote server.
EOF
    exit 1
}

# Function to check if rules exist
check_existing_rules() {
    local server_ip="$1"
    if sudo iptables -t nat -S OUTPUT 2>/dev/null | grep -q "$server_ip"; then
        return 0
    else
        return 1
    fi
}

# Function to remove rules
remove_rules() {
    local server_ip="$1"
    local signal_external="$2"
    local media_external="$3"
    
    print_info "Removing DNAT rules for $server_ip..."
    
    # Remove TCP rule
    if sudo iptables -t nat -D OUTPUT -p tcp -d "$server_ip" --dport "$SIGNAL_TCP_DEFAULT" -j DNAT --to-destination "$server_ip:$signal_external" 2>/dev/null; then
        print_success "Removed TCP DNAT rule ($SIGNAL_TCP_DEFAULT → $signal_external)"
    else
        print_info "TCP DNAT rule not found or already removed"
    fi
    
    # Remove UDP rule
    if sudo iptables -t nat -D OUTPUT -p udp -d "$server_ip" --dport "$MEDIA_UDP_DEFAULT" -j DNAT --to-destination "$server_ip:$media_external" 2>/dev/null; then
        print_success "Removed UDP DNAT rule ($MEDIA_UDP_DEFAULT → $media_external)"
    else
        print_info "UDP DNAT rule not found or already removed"
    fi
}

# Function to list rules
list_rules() {
    print_info "Current DNAT rules in nat/OUTPUT chain:"
    sudo iptables -t nat -S OUTPUT | grep -E "DNAT" || echo "No DNAT rules found"
}

# Parse options
REMOVE_MODE=false
USER_ONLY=false
LIST_MODE=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            usage
            ;;
        -r|--remove)
            REMOVE_MODE=true
            shift
            ;;
        -u|--user-only)
            USER_ONLY=true
            shift
            ;;
        -l|--list)
            LIST_MODE=true
            shift
            ;;
        *)
            break
            ;;
    esac
done

# Handle list mode
if [ "$LIST_MODE" = true ]; then
    list_rules
    exit 0
fi

# Validate arguments
if [ $# -ne 3 ]; then
    print_error "Error: Invalid number of arguments"
    echo ""
    usage
fi

SERVER_IP="$1"
SIGNAL_TCP_EXTERNAL="$2"
MEDIA_UDP_EXTERNAL="$3"

# Validate IP address format
if ! [[ "$SERVER_IP" =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
    print_error "Error: Invalid IP address format: $SERVER_IP"
    exit 1
fi

# Validate port numbers
if ! [[ "$SIGNAL_TCP_EXTERNAL" =~ ^[0-9]+$ ]] || [ "$SIGNAL_TCP_EXTERNAL" -lt 1 ] || [ "$SIGNAL_TCP_EXTERNAL" -gt 65535 ]; then
    print_error "Error: Invalid TCP port: $SIGNAL_TCP_EXTERNAL"
    exit 1
fi

if ! [[ "$MEDIA_UDP_EXTERNAL" =~ ^[0-9]+$ ]] || [ "$MEDIA_UDP_EXTERNAL" -lt 1 ] || [ "$MEDIA_UDP_EXTERNAL" -gt 65535 ]; then
    print_error "Error: Invalid UDP port: $MEDIA_UDP_EXTERNAL"
    exit 1
fi

# Handle remove mode
if [ "$REMOVE_MODE" = true ]; then
    remove_rules "$SERVER_IP" "$SIGNAL_TCP_EXTERNAL" "$MEDIA_UDP_EXTERNAL"
    exit 0
fi

# Check if rules already exist
if check_existing_rules "$SERVER_IP"; then
    print_info "Existing rules found for $SERVER_IP. Removing old rules first..."
    remove_rules "$SERVER_IP" "$SIGNAL_TCP_EXTERNAL" "$MEDIA_UDP_EXTERNAL"
    echo ""
fi

# Add new rules
print_info "Setting up DNAT rules for Isaac Sim on $SERVER_IP"
echo ""
echo "Port mapping:"
echo "  TCP: $SIGNAL_TCP_DEFAULT (default) → $SIGNAL_TCP_EXTERNAL (external)"
echo "  UDP: $MEDIA_UDP_DEFAULT (default) → $MEDIA_UDP_EXTERNAL (external)"
echo ""

if [ "$USER_ONLY" = true ]; then
    UID=$(id -u)
    print_info "Scoping rules to current user (UID: $UID)"
    
    # Add TCP rule for current user
    sudo iptables -t nat -I OUTPUT 1 -m owner --uid-owner "$UID" -p tcp -d "$SERVER_IP" --dport "$SIGNAL_TCP_DEFAULT" -j DNAT --to-destination "$SERVER_IP:$SIGNAL_TCP_EXTERNAL"
    print_success "Added TCP DNAT rule for user $USER"
    
    # Add UDP rule for current user
    sudo iptables -t nat -I OUTPUT 1 -m owner --uid-owner "$UID" -p udp -d "$SERVER_IP" --dport "$MEDIA_UDP_DEFAULT" -j DNAT --to-destination "$SERVER_IP:$MEDIA_UDP_EXTERNAL"
    print_success "Added UDP DNAT rule for user $USER"
else
    # Add TCP rule
    sudo iptables -t nat -I OUTPUT 1 -p tcp -d "$SERVER_IP" --dport "$SIGNAL_TCP_DEFAULT" -j DNAT --to-destination "$SERVER_IP:$SIGNAL_TCP_EXTERNAL"
    print_success "Added TCP DNAT rule"
    
    # Add UDP rule
    sudo iptables -t nat -I OUTPUT 1 -p udp -d "$SERVER_IP" --dport "$MEDIA_UDP_DEFAULT" -j DNAT --to-destination "$SERVER_IP:$MEDIA_UDP_EXTERNAL"
    print_success "Added UDP DNAT rule"
fi

echo ""
print_info "Verifying rules..."
sudo iptables -t nat -S OUTPUT | grep -E "$SERVER_IP.*(49100|47998)"

echo ""
print_success "DNAT rules successfully installed!"
echo ""

# Print testing instructions
cat << EOF
${YELLOW}Next steps:${NC}

1. Test TCP signaling:
   nc -vz $SERVER_IP $SIGNAL_TCP_DEFAULT

2. Monitor UDP traffic while running Isaac client:
   sudo tcpdump -n udp and host $SERVER_IP

3. To remove these rules later:
   $0 $SERVER_IP $SIGNAL_TCP_EXTERNAL $MEDIA_UDP_EXTERNAL --remove

4. To make rules persistent across reboots:
   sudo apt-get install -y iptables-persistent
   sudo netfilter-persistent save

EOF
