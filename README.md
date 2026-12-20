# homelabv2

slopped together opentofu and ansible scripts that will be revised for next homelab reset

```bash
tofu init      # download provider and initialize plugins
tofu validate  # check configuration syntax and validity
tofu plan      # preview planned changes before applying
tofu apply     # create guests and disks now
tofu output    # display guest IPs and URLs
```

```bash
ansible all -m ping                             # verify SSH connectivity to guests
ansible-playbook site.yml --syntax-check        # validate playbook syntax before running
ansible-playbook site.yml                       # configure all guests through roles
ansible-playbook site.yml --limit hermes01      # target one host for changes
ansible-playbook update-technitium.yml          # force Technitium installer to rerun
```
