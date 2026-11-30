terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region  = "eu-central-1"
  profile = "etl"
}

resource "aws_s3_bucket" "hn_raw" {
  bucket = "etl-hn-raw-samfez"
}

resource "aws_ecr_repository" "pipeline" {
  name = "aws-etl-news"
}

resource "aws_iam_role" "lambda" {
  name = "aws-etl-news-lambda"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_logs" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "lambda_s3" {
  name = "write-to-bucket"
  role = aws_iam_role.lambda.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action   = "s3:PutObject"
      Effect   = "Allow"
      Resource = "${aws_s3_bucket.hn_raw.arn}/*"
    }]
  })
}

resource "aws_lambda_function" "pipeline" {
  function_name = "aws-etl-news"
  role          = aws_iam_role.lambda.arn
  package_type  = "Image"
  image_uri     = "${aws_ecr_repository.pipeline.repository_url}:latest"
  timeout       = 60
  memory_size   = 512
}

resource "aws_cloudwatch_event_rule" "schedule" {
  name                = "aws-etl-news-schedule"
  schedule_expression = "rate(24 hours)"
}

resource "aws_cloudwatch_event_target" "lambda" {
  rule = aws_cloudwatch_event_rule.schedule.name
  arn  = aws_lambda_function.pipeline.arn
}

resource "aws_lambda_permission" "eventbridge" {
  statement_id  = "AllowEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.pipeline.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.schedule.arn
}

resource "aws_glue_catalog_database" "hn" {
  name = "hn_etl"
}

resource "aws_glue_catalog_table" "stories_raw" {
  name          = "stories_raw"
  database_name = aws_glue_catalog_database.hn.name
  table_type    = "EXTERNAL_TABLE"

  parameters = {
    "classification"                = "parquet"
    "projection.enabled"            = "true"
    "projection.date.type"          = "date"
    "projection.date.range"         = "2026-01-01,NOW"
    "projection.date.format"        = "yyyy-MM-dd"
    "projection.date.interval"      = "1"
    "projection.date.interval.unit" = "DAYS"
    "storage.location.template"     = "s3://etl-hn-raw-samfez/date=$${date}/"
  }

  partition_keys {
    name = "date"
    type = "string"
  }

  storage_descriptor {
    location      = "s3://etl-hn-raw-samfez/"
    input_format  = "org.apache.hadoop.hive.ql.io.parquet.MapredParquetInputFormat"
    output_format = "org.apache.hadoop.hive.ql.io.parquet.MapredParquetOutputFormat"

    ser_de_info {
      serialization_library = "org.apache.hadoop.hive.ql.io.parquet.serde.ParquetHiveSerDe"
    }

    columns {
      name = "id"
      type = "bigint"
    }
    columns {
      name = "title"
      type = "string"
    }
    columns {
      name = "by"
      type = "string"
    }
    columns {
      name = "time"
      type = "bigint"
    }
    columns {
      name = "url"
      type = "string"
    }
    columns {
      name = "score"
      type = "bigint"
    }
    columns {
      name = "descendants"
      type = "bigint"
    }
    columns {
      name = "type"
      type = "string"
    }
  }
}
