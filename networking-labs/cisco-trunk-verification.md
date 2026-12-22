# Cisco Switch Trunk Port Verification Guide

A quick reference and troubleshooting checklist for verifying **802.1Q trunk ports**, native VLANs, and allowed/forwarding VLAN lists on Cisco Catalyst switches via CLI (PuTTY / SSH / Console).

---

## 1. Quick Verification Commands

Run these commands from privileged EXEC mode (`enable` / `#`):

```ios
show interfaces trunk
