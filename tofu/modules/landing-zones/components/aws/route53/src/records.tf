# The records the spec publishes beside the routes', prod's alone: one record set per name and type, each TXT value split
# into the 255-character strings DNS holds, which Route 53 takes joined by "" in one value.
resource "aws_route53_record" "records" {
  for_each = { for record in var.records : "${record.name}/${record.type}" => record }
  zone_id  = data.aws_route53_zone.this.zone_id
  name     = each.value.name == "@" ? var.zone : "${each.value.name}.${var.zone}"
  type     = each.value.type
  ttl      = each.value.ttl
  records  = each.value.type == "TXT" ? [for value in each.value.values : join("\"\"", [for start in range(0, length(value), 255) : substr(value, start, 255)])] : each.value.values
}
