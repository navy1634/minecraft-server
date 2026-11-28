# Minecraftサーバーのバージョン更新

対象MinecraftとNeoForgeの対応関係、必要なJava、利用中のmodの対応状況を更新前に確認する。
[NeoForgeサーバーの更新手順](https://docs.neoforged.net/user/docs/server/)と[Java要件](https://docs.neoforged.net/user/docs/)を参照する。
NeoForge公式も、更新前のワールドバックアップを求めている。

この構成では、イメージだけ更新しても既存PVCのサーバーファイルは変わらない。
StatefulSetの初期化コンテナは空のPVCにだけイメージ内のファイルをコピーするため、更新時は停止中にPVC内のNeoForgeファイルも更新する。

## 新しいイメージを作る

`containers/minecraft-server/Dockerfile` のNeoForgeインストーラーURLと起動引数にあるバージョンを、対象のNeoForgeバージョンにそろえる。
Java要件が変わる場合は、Dockerfileの両方の `FROM` 行も対応するJavaイメージに更新する。
Javaを変更する場合は、PVC上の `user_jvm_args.txt` にある引数も互換性を確認する。
`/data/mods` にmodがある場合は、対象MinecraftとNeoForgeに対応する版を確認する。

一意なイメージタグを決め、リポジトリのルートでイメージをbuildしてpushする。
`target-version-tag` は選んだタグに置き換える。

```sh
IMAGE_TAG=target-version-tag
docker build --platform linux/amd64 --tag "registry.local:5000/minecraft-server:${IMAGE_TAG}" --file containers/minecraft-server/Dockerfile containers/minecraft-server
docker push "registry.local:5000/minecraft-server:${IMAGE_TAG}"
```

このbuild例は現在の `prd` ノードに合わせてamd64を指定している。
別アーキテクチャのクラスターへ配布する場合は、ノードに合わせて `--platform` を変更する。

## 更新前バックアップを作る

`kubectl config current-context` で対象クラスターを確認する。
以降の `kubectl` コマンドは、そのクラスターを対象に実行する。
複数クラスターで運用している場合は、対象クラスターごとにバックアップ、PVC更新、起動確認を行う。

```sh
kubectl config current-context
kubectl -n minecraft get statefulset minecraft
kubectl -n minecraft get configmap minecraft-backup-settings -o yaml
```

バックアップには `minecraft-backup-settings` ConfigMap の `retention-generations` に正の整数Xが必要になる。
ConfigMapがない場合は、運用で決めたXを入力して作成する。

```sh
printf '保持する世代数X（正の整数）: '
IFS= read -r RETENTION_GENERATIONS
kubectl -n minecraft create configmap minecraft-backup-settings \
  --from-literal="retention-generations=${RETENTION_GENERATIONS}"
```

ConfigMapが既にある場合は、`retention-generations` が正の整数であることを確認する。
値がない、または不正な場合は `kubectl -n minecraft edit configmap minecraft-backup-settings` で修正する。
この値が未設定・不正な場合、バックアップJobは失敗する。

20:00 JSTの起動CronJobが有効な環境では、その実行時刻と重ならない時間に作業する。
StatefulSetを停止し、Podが終了したことを確認する。

```sh
kubectl -n minecraft scale statefulset/minecraft --replicas=0
kubectl -n minecraft wait --for=delete pod/minecraft-0 --timeout=6m
```

既存のバックアップCronJobから手動Jobを作成し、完了を待つ。

```sh
BACKUP_JOB="minecraft-version-backup-$(date +%Y%m%d-%H%M%S)"
kubectl -n minecraft create job "${BACKUP_JOB}" --from=cronjob/minecraft-backup
kubectl -n minecraft wait --for=condition=complete "job/${BACKUP_JOB}" --timeout=95m
```

Jobが完了しない場合は更新を中止する。
アーカイブが作成され、展開可能であることを[復元手順の「アーカイブを確認する」](minecraft-backup-restore.md#アーカイブを確認する)に従って確認する。
現在の `prd` overlayでは、バックアップPVは `sandbox-server` の `/var/lib/minecraft/backups` にある。
別のoverlayを使う場合は、そのoverlayでバックアップPVのnodeとpathを確認する。

## PVC内のNeoForgeファイルを更新する

バックアップ確認後、サーバーを停止したまま、前の手順と同じ `IMAGE_TAG` を指定して一時Jobを作る。
Jobは新イメージの `libraries` だけをPVCへコピーする。
ワールド、mod、設定、既存の `user_jvm_args.txt` は変更しない。

```sh
IMAGE_TAG=target-version-tag
JOB_NAME="minecraft-runtime-update-$(date +%Y%m%d-%H%M%S)"
kubectl create -f - <<YAML
apiVersion: batch/v1
kind: Job
metadata:
  name: ${JOB_NAME}
  namespace: minecraft
spec:
  backoffLimit: 0
  template:
    spec:
      restartPolicy: Never
      securityContext:
        runAsNonRoot: true
        runAsUser: 1000
        runAsGroup: 1000
        seccompProfile:
          type: RuntimeDefault
      containers:
        - name: copy-libraries
          image: registry.local:5000/minecraft-server:${IMAGE_TAG}
          imagePullPolicy: Always
          command: ["/bin/sh", "-ec"]
          args:
            - mkdir -p /data/libraries && cp -a /opt/minecraft/libraries/. /data/libraries/
          securityContext:
            allowPrivilegeEscalation: false
            capabilities:
              drop:
                - ALL
            readOnlyRootFilesystem: true
          volumeMounts:
            - name: data
              mountPath: /data
      volumes:
        - name: data
          persistentVolumeClaim:
            claimName: minecraft-data
YAML
```

Jobの完了を待つ。
完了しない場合はログを確認し、サーバーを起動しない。

```sh
kubectl -n minecraft wait --for=condition=complete "job/${JOB_NAME}" --timeout=10m
```

失敗時はJobのログを確認する。

```sh
kubectl -n minecraft logs "job/${JOB_NAME}"
```

成功したJobは削除する。

```sh
kubectl -n minecraft delete job "${JOB_NAME}"
```

## Argo CDから新しいイメージを起動する

`manifests/overlays/prd/kustomization.yaml` の `minecraft-server` の `newTag` を `IMAGE_TAG` と同じ値にする。
更新前の `newTag` を記録しておく。
変更を `main` に反映する。

対象のArgo CDにMinecraft Applicationがない場合は、対象クラスターのArgo CDへ登録する。

```sh
kubectl -n argocd get application minecraft
```

上のコマンドが `NotFound` になった場合は、リポジトリのルートから次を実行する。

```sh
kubectl apply -k manifests/argocd
```

Applicationが既にある場合は、自動同期の完了を待つ。
StatefulSetのイメージが指定したタグになったことを確認する。

```sh
kubectl -n minecraft get statefulset minecraft \
  -o jsonpath='{.spec.template.spec.containers[?(@.name=="minecraft")].image}{"\n"}'
```

このApplicationはレプリカ数を同期対象外にしているため、更新中の0レプリカ状態は同期後も維持される。
イメージを確認してからStatefulSetを1レプリカに戻し、起動を確認する。

```sh
kubectl -n minecraft scale statefulset/minecraft --replicas=1
kubectl -n minecraft rollout status statefulset/minecraft --timeout=10m
kubectl -n minecraft get pod minecraft-0
```

最後に、普段使っているTailscale経由の接続先からMinecraftへ接続する。

## 更新に失敗した場合

サーバーを停止したままにし、イメージタグを更新前の値へ戻す。
旧タグへの変更を `main` に反映し、Argo CDの同期を確認する。
その後、更新前に作成したバックアップを[Minecraftサーバーのバックアップ復元手順](minecraft-backup-restore.md)に従って復元してから起動する。
ワールドデータは新バージョンで変換されることがあるため、イメージタグだけを戻して起動しない。
