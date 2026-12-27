provider_credentials = ${jsonencode(provider_credentials)}

autoglue_cluster_name = "${autoglue_cluster_name}"

autoglue_key        = "${autoglue_key}"
autoglue_org_secret = "${autoglue_org_secret}"
autoglue_base_url   = "${autoglue_base_url}"

aws_access_key_id     = "${aws_access_key_id}"
aws_secret_access_key = "${aws_secret_access_key}"
domain_name           = "${domain_name}"
route53_zone_id       = "${route53_zone_id}"
route53_region        = "${route53_region}"
autoglue_credentials_id = "${autoglue_credentials_id}"
%{ if include_waggle_credentials ~}

waggle_endpoint = "${waggle_endpoint}"
waggle_api_key = "${waggle_api_key}"
waggle_datacenter_id = "${waggle_datacenter_id}"
%{ endif ~}
%{ if calico_config != null ~}

calico_config = ${jsonencode(calico_config)}
%{ endif ~}