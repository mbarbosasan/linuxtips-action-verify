# Check Lint and Scan Docker/Terraform Vulnerabilities

Action criada para o curso de GitHub Actions da LINUXtips.

Executa lint e scans de segurança em imagens Docker e em infraestrutura como código (Terraform), cria issues com os achados e reabre issues fechadas quando o problema voltar a aparecer.

## Steps

- **Install Dependencies / Install Apps for Scan**: instala `curl`, `jq`, `wget`, `gnupg`, Hadolint, Trivy e Terrascan.
- **Build da imagem Docker** usando o contexto informado.
- **Hadolint**: lint do Dockerfile.
- **Trivy Image**: scan de vulnerabilidades `HIGH`/`CRITICAL` na imagem construída.
- **Terrascan**: scan de violações de políticas em arquivos Terraform (`-i terraform -t aws`).
- **Trivy Config**: scan de más configurações em arquivos IaC.
- **Fail If Problems Were Found**: falha o job quando problemas são encontrados.

## Inputs

| Input | Descrição | Default |
| --- | --- | --- |
| `docker-context` | Diretório onde está o Dockerfile dentro do repositório | `.` |

## Exemplo de uso

```yaml
permissions:
  issues: write

jobs:
  call-scan:
    runs-on: ubuntu-latest
    steps:
      - uses: mbarbosasan/linuxtips-action-verify@v1.0.0
        with:
          docker-context: 'app'
```
