# Espejo bidireccional GitHub ↔ GitLab

Este repositorio vive en dos plataformas y se sincroniza automáticamente:

| Plataforma | Repositorio | Rama |
|---|---|---|
| GitHub (origen) | `BENDER35/sc_autoinst_mac_C20` | `main` |
| GitLab (espejo) | `BENDER_5000/sc_autoinst_mac_C20` | `main` |

La sincronización es **bidireccional**: un push en cualquiera de los dos lados
acaba en el otro en pocos segundos.

## Cómo funciona

1. Un push a `main` dispara:
   - GitHub Actions → `.github/workflows/mirror-to-gitlab.yml`
   - GitLab CI/CD → `.gitlab-ci.yml`
2. El trabajo comprueba el último mensaje de commit.
   - Si contiene `[skip mirror]`, termina: es un commit generado por el mirror.
   - Si no, consulta la rama `main` del otro lado.
3. Si las ramas divergieron, hace `git merge` (nunca fuerza un push).
4. Si el commit resultante no lleva marcador, añade un commit vacío:
   `chore: mirror from GitHub [skip mirror]` o
   `chore: mirror from GitLab [skip mirror]`.
5. Empuja ese commit **a los dos repositorios**. El push de vuelta dispara el
   otro trabajo, que ve el marcador y no reenvía nada. Así se evita el bucle.

> Si hay conflictos reales, el trabajo falla con un mensaje claro. No se pierde
> información: hay que resolver el conflicto a mano y volver a hacer push.

## Credenciales

| Secreto | Dónde | Uso |
|---|---|---|
| `GL_DEPLOY_KEY` | GitHub Actions (secret) | Clave SSH de despliegue con permiso de escritura en el proyecto de GitLab. |
| `GH_TOKEN` | GitLab CI/CD (variable enmascarada y protegida) | Token de GitHub con ámbitos `repo` y `workflow`. |

La clave privada **nunca** se guarda en el repositorio. GitLab usa la clave
pública como *deploy key* con `can_push=true`; GitHub usa el token por HTTPS.

### Renovar las credenciales

```bash
ssh-keygen -t ed25519 -C "mirror-bot" -f /tmp/gl_deploy -N ""
# Pública: GitLab > Project > Settings > Deploy keys > Add deploy key
#          (Allow write access = ON)
# Privada: gh secret set GL_DEPLOY_KEY -R BENDER35/sc_autoinst_mac_C20 < /tmp/gl_deploy

gh auth token | glab variable set GH_TOKEN -R BENDER_5000/sc_autoinst_mac_C20 \
  --masked --protected
```

## Verificación manual

### 1. GitHub → GitLab

```bash
echo "$(date -Is) prueba github -> gitlab" >> docs/MIRROR.md
git add docs/MIRROR.md
git commit -m "test: verificar mirror github -> gitlab"
git push origin main
gh run watch
git ls-remote https://gitlab.com/BENDER_5000/sc_autoinst_mac_C20.git refs/heads/main
```

### 2. GitLab → GitHub

```bash
echo "$(date -Is) prueba gitlab -> github" >> docs/MIRROR.md
git add docs/MIRROR.md
git commit -m "test: verificar mirror gitlab -> github"
git push gitlab main
glab ci status
git ls-remote https://github.com/BENDER35/sc_autoinst_mac_C20.git refs/heads/main
```

### 3. Comparar hashes

```bash
git fetch origin main && git fetch gitlab main
echo "GitHub : $(git rev-parse origin/main)"
echo "GitLab : $(git rev-parse gitlab/main)"
```

Ambos hashes deben coincidir.

## Estado de la verificación

- [ ] Repositorios creados en GitHub y GitLab
- [ ] Workflow de GitHub instalado
- [ ] Pipeline de GitLab instalado
- [ ] `GL_DEPLOY_KEY` configurado
- [ ] `GH_TOKEN` configurado
- [ ] Push de prueba GitHub → GitLab
- [ ] Push de prueba GitLab → GitHub
- [ ] Hashes finales iguales en `main`

La comprobación real se registra al final de este archivo tras configurar los
secretos.

## Recuperación

Si los repositorios divergen y el merge automático falla:

```bash
git fetch origin main && git fetch gitlab main
git checkout -b fix-mirror origin/main
git merge gitlab/main
# resolver conflictos, commit, push a ambos lados
git push origin fix-mirror:main
git push gitlab fix-mirror:main
```

No uses `--force` salvo que hayas confirmado que un lado está corrupto.
2026-11-28T05:30:21+01:00 prueba github -> gitlab
2026-11-28T05:31:04+01:00 prueba gitlab -> github
