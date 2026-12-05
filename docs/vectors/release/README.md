# Release bundle vectors

`bundle-v1.json` pairs the `core-mvp.1` release assets: specification text, canonical example bytes, seven expected identities, two positive proof vectors, six negative proof vectors, and the `cost-v1` baseline.

```sh
python3 script/release_bundle_check.py --bundle docs/vectors/release/bundle-v1.json --root .
python3 script/release_bundle_test.py
```

The checker verifies paths, pinned digests and cross-record identity agreement. It does not replay the proof vectors or recompute the cost table; `docs/vectors/proof/` and `docs/vectors/cost/` keep those checks separate. See `docs/RELEASE-BUNDLE.md` for the field contract and boundaries.
