# Home Assistant add-on custom

Repository with cutoms ha add-ons


[![Open your Home Assistant instance and show the add add-on repository dialog with a specific repository URL pre-filled.](https://my.home-assistant.io/badges/supervisor_add_addon_repository.svg)](https://my.home-assistant.io/redirect/supervisor_add_addon_repository/?repository_url=https%3A%2F%2Fgithub.com%2Fhome-assistant%2Faddons-example)

## Add-ons

This repository contains the following add-ons

### [dnsmasq-dhcp](./dnsmasqdhcp)

![Supports aarch64 Architecture][aarch64-shield]
![Supports amd64 Architecture][amd64-shield]

### [Herse](./herse)

![Supports aarch64 Architecture][aarch64-shield]
![Supports amd64 Architecture][amd64-shield]

Bastion SSH pour le réseau local. Code et image dans
[k0s1nski/herse](https://github.com/k0s1nski/herse) : le dossier `herse/` est recopié
automatiquement par la CI de herse à chaque nouvelle version, ne pas le modifier ici.

## Releases

Every push to `main` that changes an add-on bumps its version, adds a
`CHANGELOG.md` entry from the commit subjects, tags `<addon>-v<version>`
and publishes the image.

- Patch bump by default (`1.1.28` -> `1.1.29`)
- Put `#minor` or `#major` in a commit message for a bigger bump
- Edit `version` in `config.yaml` yourself to pick an exact version

Add-ons without a `Dockerfile` (like `herse`) are skipped: their image is
built and versioned in their own repository.

<!--

Notes to developers after forking or using the github template feature:
- While developing comment out the 'image' key from 'example/config.yaml' to make the supervisor build the addon
  - Remember to put this back when pushing up your changes.
- When you merge to the 'main' branch of your repository a new build will be triggered.
  - Make sure you adjust the 'version' key in 'example/config.yaml' when you do that.
  - Make sure you update 'example/CHANGELOG.md' when you do that.
  - The first time this runs you might need to adjust the image configuration on github container registry to make it public
  - You may also need to adjust the github Actions configuration (Settings > Actions > General > Workflow > Read & Write)
- Adjust the 'image' key in 'example/config.yaml' so it points to your username instead of 'home-assistant'.
  - This is where the build images will be published to.
- Rename the example directory.
  - The 'slug' key in 'example/config.yaml' should match the directory name.
- Adjust all keys/url's that points to 'home-assistant' to now point to your user/fork.
- Share your repository on the forums https://community.home-assistant.io/c/projects/9
- Do awesome stuff!
 -->

[aarch64-shield]: https://img.shields.io/badge/aarch64-yes-green.svg
[amd64-shield]: https://img.shields.io/badge/amd64-yes-green.svg
