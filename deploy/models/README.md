# Model downloads

The app doesn't bundle the Forest Shuffle card detector (37 MB). The iOS and
Android apps download it on first use and keep it in their cache folder; the
web app has ONNX Runtime Web fetch it, and the browser caches it.

It is served from https://models.apps2.livemotion.ch by the Coolify app
`open-game-scores-models` (uuid `v5otu0gj4qejlzkcq4tjezcv`, project Open Game
Scores):

- image `nginx:1.27-alpine`, health check `/healthz`
- [nginx.conf](nginx.conf) as a Coolify file mount at
  `/etc/nginx/conf.d/default.conf`; after changing it here, update the mount
  (`coolify app storage update v5otu0gj4qejlzkcq4tjezcv --uuid dzi9ouwfkoovlgjpffpswodi --type file --content "$(cat deploy/models/nginx.conf)"`)
  and redeploy
- the Docker volume `v5otu0gj4qejlzkcq4tjezcv-models` at
  `/usr/share/nginx/html`, which holds the models

Layout:

```
/forest-shuffle/<version>/forest_shuffle_cards_rfdetr.onnx
/forest-shuffle/<version>/forest_shuffle_cards.labels.txt
/forest-shuffle/<version>/SHA256SUMS
```

Files are served with CORS (`*`), a one-year immutable cache and range
requests. Requests are not logged (the privacy policy says so).

## A new model

1. Train and quantize it (`tool/train_detector/README.md`).
2. Upload it under a new version; versions are never overwritten, because
   installed apps pin theirs by hash:
   ```sh
   deploy/models/upload.sh rfdetr-small-640-v17-int8 path/to/model.int8.onnx \
       assets/models/forest_shuffle_cards.labels.txt
   ```
3. Paste the printed `ModelFile` into
   `lib/games/forest_shuffle/detector/model_file.dart` and release the app.
   Apps delete their old copy after downloading the new one.

Keep old versions on the server as long as app releases that use them are in
use.
