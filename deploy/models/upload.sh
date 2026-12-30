#!/usr/bin/env bash
# Uploads a model version to https://models.apps2.livemotion.ch.
#
#   deploy/models/upload.sh <version> <model.onnx> [labels.txt]
#
# The files land in /forest-shuffle/<version>/ as forest_shuffle_cards_rfdetr.onnx
# (and forest_shuffle_cards.labels.txt) with a SHA256SUMS file. Versions never
# change once uploaded: installed apps pin them by hash, so the script refuses
# to overwrite one. It prints the ModelFile to paste into
# lib/games/forest_shuffle/detector/model_file.dart.
set -euo pipefail

version=${1:?version, e.g. rfdetr-small-640-v17-int8}
model=${2:?path to the .onnx file}
labels=${3:-}
server=lm@coolify.apps2.livemotion.ch
volume=v5otu0gj4qejlzkcq4tjezcv-models
base=https://models.apps2.livemotion.ch/forest-shuffle

[[ $version =~ ^[a-z0-9][a-z0-9.-]*$ ]] || { echo "bad version: $version" >&2; exit 1; }

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/$version"
cp "$model" "$stage/$version/forest_shuffle_cards_rfdetr.onnx"
[[ -n $labels ]] && cp "$labels" "$stage/$version/forest_shuffle_cards.labels.txt"
(cd "$stage/$version" && sha256sum -- * > SHA256SUMS)

remote_tmp=$(ssh "$server" mktemp -d)
scp -q -r "$stage/$version" "$server:$remote_tmp/"
ssh "$server" "set -e
  dir=\$(sudo docker volume inspect -f '{{.Mountpoint}}' $volume)/forest-shuffle
  if sudo test -e \"\$dir/$version\"; then echo 'version $version exists already' >&2; rm -rf $remote_tmp; exit 1; fi
  sudo mkdir -p \"\$dir\"
  sudo mv $remote_tmp/$version \"\$dir/\"
  rm -rf $remote_tmp
  sudo chown -R root:root \"\$dir/$version\"
  sudo chmod -R a+rX,go-w \"\$dir/$version\""

url="$base/$version/forest_shuffle_cards_rfdetr.onnx"
hash=$(curl -fsS "$url" | sha256sum | cut -d' ' -f1)
expected=$(sha256sum "$model" | cut -d' ' -f1)
[[ $hash == "$expected" ]] || { echo "served file differs: $hash" >&2; exit 1; }

cat <<EOF
Uploaded $url

final forestShuffleCardModel = ModelFile(
  version: '$version',
  url: Uri.parse('$base/'
      '$version/forest_shuffle_cards_rfdetr.onnx'),
  sha256: '$hash',
  size: $(stat -c %s "$model"),
);
EOF
