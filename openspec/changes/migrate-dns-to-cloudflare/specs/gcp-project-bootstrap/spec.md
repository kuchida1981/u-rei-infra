# Spec Delta

## MODIFIED Requirements

### Requirement: 既存の共有GCPプロジェクトの再利用
システムは、n8n-ops・vaultwarden-hostingと共有の既存GCPプロジェクト(`kuchida-devel`)上にリソースをプロビジョニングしなければならない(SHALL)。このリポジトリのために新規GCPプロジェクトを作成してはならない(SHALL NOT)。Terraform bootstrapは、少なくともIAM・IAM Credentials・Cloud Resource Manager・Storage・STSの各APIが有効であることを保証しなければならない(SHALL)。Cloud DNS APIの有効化は要求しない。

#### Scenario: bootstrapのterraform applyで既存プロジェクトにリソースが作成される
- **WHEN** `terraform/bootstrap`で`terraform apply`を実行する
- **THEN** 新規プロジェクトは作成されず、既存の`kuchida-devel`プロジェクト内にこのリポジトリ専用のリソースが作成され、必要なAPIが有効な状態になる

## RENAMED Requirements

- FROM: `### Requirement: DNS管理に絞ったCI権限`
- TO: `### Requirement: 最小権限のCI権限`

## MODIFIED Requirements

### Requirement: 最小権限のCI権限
システムは、Terraform CI用サービスアカウントに対し、tfstateバケットの管理に必要な権限のみを付与しなければならない(SHALL)。DNSの管理はCloudflare APIトークンで行うためGCPのDNS権限(`roles/dns.admin`)を付与してはならず(SHALL NOT)、プロジェクト全体に対する広範なオーナー権限も付与してはならない(SHALL NOT)。

#### Scenario: CI用サービスアカウントの権限を確認する
- **WHEN** Terraform CI用サービスアカウントに付与されたIAMロールを確認する
- **THEN** tfstateバケットへの`storage.objectAdmin`のみが付与されており、`roles/dns.admin`やそれ以外の広範な権限は付与されていない
