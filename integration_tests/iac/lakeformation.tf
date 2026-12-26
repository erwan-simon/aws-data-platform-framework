# DROP is now granted to the check_and_clean task by additional_table_permissions (see pipeline.tf). The former declaration
# is forgotten, not destroyed: destroying it would revoke the permissions which the framework has just granted.
removed {
  from = aws_lakeformation_permissions.allow_check_and_clean_to_delete_the_tables
  lifecycle {
    destroy = false
  }
}
