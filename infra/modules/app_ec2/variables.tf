variable "name_prefix" { type=string }
variable "vpc_id" { type=string }
variable "subnet_id" { type=string }
variable "instance_type" { type=string default="t3.micro" }
variable "allow_ssh_cidr" { type=string default="0.0.0.0/0" }
