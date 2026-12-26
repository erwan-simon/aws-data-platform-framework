resource "aws_lakeformation_permissions" "give_access_to_data_location" {
  principal   = aws_iam_role.emr_serverless_task.arn
  permissions = ["DATA_LOCATION_ACCESS"]

  data_location {
    arn = var.domain_object.lakeformation_data_location_arn
  }
}

# Lake Formation keeps one set of permissions per principal and resource, and the AWS provider compares that whole set
# with what each aws_lakeformation_permissions declares. Two declarations on the same principal and resource therefore
# replace (revoke, then grant) each other at every apply, so each task role gets exactly one per database and one per
# "all the tables of a database".
locals {
  # The domain database and the pipeline database can be the same one.
  lakeformation_databases = var.grant_database_permissions ? toset(compact([
    var.domain_object.domain_glue_database_name,
    var.pipeline_database_name
  ])) : toset([])

  lakeformation_input_databases = distinct([for table in var.task_configuration.input_tables : split(".", table)[0]])
  lakeformation_table_permissions_by_database = {
    for database in setunion(local.lakeformation_input_databases, keys(var.task_configuration.additional_table_permissions)) :
    database => distinct(concat(
      contains(local.lakeformation_input_databases, database) ? ["DESCRIBE", "SELECT"] : [],
      lookup(var.task_configuration.additional_table_permissions, database, [])
    ))
  }
}

resource "aws_lakeformation_permissions" "databases" {
  for_each    = local.lakeformation_databases
  principal   = aws_iam_role.emr_serverless_task.arn
  permissions = ["CREATE_TABLE", "ALTER"]

  database {
    name = each.value
  }
}

resource "aws_lakeformation_permissions" "tables" {
  for_each  = local.lakeformation_table_permissions_by_database
  principal = aws_iam_role.emr_serverless_task.arn
  # ALL already includes the others
  permissions = contains(each.value, "ALL") ? ["ALL"] : each.value

  table {
    database_name = "${local.database_prefix}${each.key}"
    wildcard      = true # you cannot specify the tables themselves because they may not exist yet if they are created by this pipeline
  }
}

# Former declarations, several of which could target the same principal and resource. They are forgotten, not destroyed:
# destroying them would revoke the permissions which the resources above have just granted.
removed {
  from = aws_lakeformation_permissions.give_write_access_to_pipeline_database
  lifecycle {
    destroy = false
  }
}

removed {
  from = aws_lakeformation_permissions.give_write_access_to_domain_database
  lifecycle {
    destroy = false
  }
}

removed {
  from = aws_lakeformation_permissions.give_read_access_to_tables_to_read
  lifecycle {
    destroy = false
  }
}
