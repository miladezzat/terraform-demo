module "vpc" { source="terraform-aws-modules/vpc/aws" version="~> 5.0" name="${var.project}-vpc" cidr="10.0.0.0/16" azs=["${var.aws_region}a","${var.aws_region}b"] public_subnets=["10.0.1.0/24","10.0.2.0/24"] enable_nat_gateway=false single_nat_gateway=false }
module "app" { source="../../modules/app_ec2" name_prefix="${var.project}" vpc_id=module.vpc.vpc_id subnet_id=module.vpc.public_subnets[0] instance_type=var.instance_type allow_ssh_cidr="0.0.0.0/0" }
output "web_public_ip" { value = module.app.public_ip }
output "web_url" { value = "http://${module.app.public_ip}" }
