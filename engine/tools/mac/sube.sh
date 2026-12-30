# lo que haya hasta ahora, a la rama gw-mac-log-<máquina>
T=$(mktemp -d); cp -R $RUNNER_TEMP/out/. $T/ 2>/dev/null; cd $T && git init -q && git checkout -q -b gw-mac-log-$M
git config user.name "aether-ci"; git config user.email "ci@aethercode.local"
date -u > hora.txt; git add -A && git commit -qm "mac $N"
git push -q -f "https://x-access-token:$TOKEN@github.com/$REPO.git" gw-mac-log-$M
