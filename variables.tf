# variables.tf

# Common Configuration
variable "environment" {
  description = "Environment name (e.g., dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "stage" {
  description = "Deployment stage name (e.g., dev, staging, prod) - used for resource naming"
  type        = string
  default     = "dev"
}

variable "prefix" {
  description = "Prefix for resource names, will be combined with stage"
  type        = string
  default     = "gameserver"
}

variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "gameserver"
}

variable "region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

# API Gateway Configuration
variable "websocket_prefix" {
  description = "Prefix for WebSocket resources"
  type        = string
  default     = "gameserver"
}

variable "websocket_stage_name" {
  description = "Name of the WebSocket API stage"
  type        = string
  default     = "dev"
}

# Cognito Configuration
variable "admin_role_name" {
  description = "Name of the Cognito Admin Role"
  type        = string
  default     = "gameserver-admin"
}

variable "app_client_name" {
  description = "Name of the Cognito User Pool Client"
  type        = string
  default     = "gameserver-client"
}

variable "user_pool_name" {
  description = "Name of the Cognito User Pool"
  type        = string
  default     = "gameserver-users"
}

# EC2 Instance Configuration
variable "enable_ec2_server" {
  description = "Deploy the dedicated EC2 Minecraft server and VPC (set false for $0/idle Serverless Voice-Only mode)"
  type        = bool
  default     = true
}

variable "ami_id" {
  description = "AMI ID for the EC2 instance (optional, will use latest Amazon Linux 2023 matching architecture if not specified)"
  type        = string
  default     = null
}

variable "instance_type" {
  description = "Instance type for the EC2 instance"
  type        = string
  default     = "t4g.medium"
}

# EventBridge Configuration
variable "event_bus_name" {
  description = "Name of the EventBridge event bus"
  type        = string
  default     = "gameserver-events"
}

variable "event_detail_type" {
  description = "Detail type for EventBridge events"
  type        = string
  default     = "AudioProcessing"
}

variable "event_source" {
  description = "Source for EventBridge events"
  type        = string
  default     = "gameserver.audio"
}

variable "log_retention_days" {
  description = "Number of days to retain CloudWatch logs"
  type        = number
  default     = 30
}

# Feature & FinOps Flags
variable "enable_echo_mode" {
  description = "Echo audio back to the sender (testing only; keep false for real sessions)"
  type        = bool
  default     = false
}

variable "enable_direct_broadcast" {
  description = "Enable low-latency direct broadcast in message Lambda before EventBridge archival"
  type        = bool
  default     = true
}

variable "enable_audio_archival" {
  description = "Publish audio packets to EventBridge/S3 for archival (disable in prod to save 100% S3 PUT & EventBridge costs)"
  type        = bool
  default     = false
}

variable "max_voice_distance" {
  description = "Maximum 3D block distance for proximity voice filtering (0 = global)"
  type        = number
  default     = 64
}

variable "enable_custom_authorizer" {
  description = "Enable the Lambda authorizer on the WebSocket $connect route (API key from SSM). Disabling it leaves $connect open to anyone."
  type        = bool
  default     = true
}

# Lambda Configuration
variable "lambda_environment_variables" {
  description = "Additional environment variables for Lambda functions"
  type        = map(string)
  default     = {}
}

variable "lambda_functions" {
  description = "Map of Lambda function names to their deployment package paths"
  type        = map(string)
  default = {
    connect        = "lambda/connect.zip"
    disconnect     = "lambda/disconnect.zip"
    message        = "lambda/message.zip"
    process_audio  = "lambda/process_audio.zip"
    validate_audio = "lambda/validate_audio.zip"
    authorizer     = "lambda/authorizer.zip"
  }
}

# Security Group Configuration
variable "allowed_game_ips" {
  description = "List of IPs allowed to connect to the game server"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "game_port" {
  description = "Port for the Minecraft game server"
  type        = number
  default     = 25565
}

variable "game_protocol" {
  description = "Protocol for the Minecraft game server"
  type        = string
  default     = "tcp"
}

variable "security_group_name" {
  description = "Name of the security group"
  type        = string
  default     = "gameserver-sg"
}

variable "ssh_cidr" {
  description = "CIDR block for SSH access (set empty string to disable port 22 and rely strictly on SSM)"
  type        = string
  default     = ""
}

variable "websocket_port" {
  description = "Port for WebSocket connections"
  type        = number
  default     = 8080
}

# Storage Configuration
variable "audio_bucket_name" {
  description = "Name of the S3 bucket for audio storage"
  type        = string
  default     = "gameserver-audio-storage"
}

variable "audio_retention_days" {
  description = "Number of days to retain raw audio chunks in S3"
  type        = number
  default     = 7
}

variable "connections_table" {
  description = "Base name for the DynamoDB WebSocket connections table"
  type        = string
  default     = "voice-chat-connections"
}

# VPC and Network Configuration
variable "availability_zones" {
  description = "Availability zones"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

variable "public_subnets_cidr" {
  description = "CIDR blocks for public subnets"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "vpc_name" {
  description = "Name of the VPC"
  type        = string
  default     = "gameserver-vpc"
}
