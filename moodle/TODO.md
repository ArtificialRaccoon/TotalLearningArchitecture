# Moodle TODO

- [ ] Bake pinned `mod_cmi5launch` (`adlnet/Moodle-mod_cmi5launch`) into `moodle/image/` at `mod/cmi5launch`
- [ ] Bake pinned `mod_goone` (Go1) and `logstore_xapi` plugins into `moodle/image/`
- [ ] Deploy ADL CATAPULT cmi5 player (`adlnet/CATAPULT/player`)
- [ ] Expose CATAPULT (`cmi5.example.com`) and `lrsql` (`lrs.example.com`) via Istio `VirtualService`
- [ ] Add Moodle bootstrap `Job` running `admin/cli/upgrade.php --non-interactive`
- [ ] Configure `cmi5launch` via `admin/cli/cfg.php` using Kubernetes `Secret` (LRS URL with trailing `/`, player URL without trailing `/`)
- [ ] Add `moodle-client` OIDC client to `keycloak/realm/tla-realm.json`
- [ ] Add `moodle` DB/user to `platform/postgres` and wire `platform/redis`

