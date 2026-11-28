#!/usr/bin/with-contenv bashio
# shellcheck shell=bash
# ==============================================================================
# DNSMASQ and HOSTAPD config
# ==============================================================================

OPTIONS="/data/options.json"

opt() {
  jq -r --arg key "$1" '.[$key] // empty' "${OPTIONS}"
}

# --- IPv4 helpers -------------------------------------------------------------

is_ipv4() {
  local IFS=. octet
  local -a octets
  [[ "$1" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] || return 1
  read -r -a octets <<< "$1"
  for octet in "${octets[@]}"; do
    (( 10#${octet} <= 255 )) || return 1
  done
}

ip_to_int() {
  local IFS=. a b c d
  read -r a b c d <<< "$1"
  echo $(( (10#$a << 24) | (10#$b << 16) | (10#$c << 8) | 10#$d ))
}

int_to_ip() {
  echo "$(( ($1 >> 24) & 255 )).$(( ($1 >> 16) & 255 )).$(( ($1 >> 8) & 255 )).$(( $1 & 255 ))"
}

# --- DHCP network checks --------------------------------------------------------
# With the access point on, the subnet comes from hostapd_address and every
# DHCP option must fit in it. Otherwise it comes from dhcp_range + dhcp_netmask.

check_dhcp_network() {
  local ap="$1" address ip="" prefix mask network broadcast subnet
  local errors=() range start end key value netmask

  range="$(opt dhcp_range)"
  start="${range%%,*}"
  end="${range#*,}"
  netmask="$(opt dhcp_netmask)"

  if [[ "${ap}" == "true" ]]; then
    address="$(opt hostapd_address)"
    ip="${address%/*}"
    prefix="${address#*/}"
    if ! is_ipv4 "${ip}" || ! [[ "${prefix}" =~ ^[0-9]+$ ]] \
      || (( prefix < 8 || prefix > 30 )); then
      bashio::exit.nok "hostapd_address '${address}' must look like 192.168.50.1/24 (prefix 8 to 30)"
    fi
    mask=$(( (0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF ))
    network=$(( $(ip_to_int "${ip}") & mask ))
  else
    if ! is_ipv4 "${netmask}"; then
      bashio::exit.nok "dhcp_netmask '${netmask}' is not a valid netmask"
    fi
    mask=$(ip_to_int "${netmask}")
    prefix=0
    while (( prefix < 32 && (mask & (1 << (31 - prefix))) )); do (( prefix++ )) || true; done
    if (( mask != ((0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF) || prefix < 8 || prefix > 30 )); then
      bashio::exit.nok "dhcp_netmask '${netmask}' is not a valid netmask (/8 to /30)"
    fi
    if ! is_ipv4 "${start}"; then
      bashio::exit.nok "dhcp_range '${range}' must be two addresses, e.g. 192.168.1.100,192.168.1.200"
    fi
    network=$(( $(ip_to_int "${start}") & mask ))
  fi
  broadcast=$(( network | (~mask & 0xFFFFFFFF) ))
  subnet="$(int_to_ip "${network}")/${prefix}"

  in_subnet() {
    is_ipv4 "$1" && (( ($(ip_to_int "$1") & mask) == network ))
  }
  is_host() {
    (( $(ip_to_int "$1") != network && $(ip_to_int "$1") != broadcast ))
  }

  if [[ -n "${ip}" ]] && ! is_host "${ip}"; then
    errors+=("hostapd_address ${ip} is the network or broadcast address of ${subnet}")
  fi

  if [[ "${netmask}" != "$(int_to_ip "${mask}")" ]]; then
    errors+=("dhcp_netmask must be $(int_to_ip "${mask}") to match hostapd_address /${prefix}")
  fi

  if [[ "${range}" != *,* ]] || ! in_subnet "${start}" || ! in_subnet "${end}"; then
    errors+=("dhcp_range '${range}' must be two addresses in ${subnet}, e.g. $(int_to_ip $((network + 100))),$(int_to_ip $((network + 200)))")
  elif ! is_host "${start}" || ! is_host "${end}"; then
    errors+=("dhcp_range '${range}' includes the network or broadcast address of ${subnet}")
  elif (( $(ip_to_int "${start}") > $(ip_to_int "${end}") )); then
    errors+=("dhcp_range '${range}' starts after it ends")
  elif [[ -n "${ip}" ]] && (( $(ip_to_int "${ip}") >= $(ip_to_int "${start}") && $(ip_to_int "${ip}") <= $(ip_to_int "${end}") )); then
    errors+=("dhcp_range '${range}' contains the access point address ${ip}")
  fi

  for key in dhcp_router dhcp_dns dhcp_ntp; do
    value="$(opt "${key}")"
    [[ -z "${value}" ]] && continue
    if ! is_ipv4 "${value}"; then
      errors+=("${key} '${value}' is not an IPv4 address")
    elif ! in_subnet "${value}"; then
      if [[ "${key}" == "dhcp_router" ]]; then
        errors+=("dhcp_router ${value} is outside ${subnet}${ip:+; use ${ip}}")
      else
        bashio::log.warning "${key} ${value} is outside ${subnet}; DHCP clients may not reach it${ip:+ (use ${ip})}"
      fi
    fi
  done

  while read -r value; do
    [[ -z "${value}" ]] && continue
    if ! in_subnet "${value}"; then
      bashio::log.warning "Static DHCP host ${value} is outside ${subnet} and will not be served"
    fi
  done < <(jq -r '.dhcp_static_hosts[]?.ip' "${OPTIONS}")

  if (( ${#errors[@]} > 0 )); then
    for value in "${errors[@]}"; do
      bashio::log.error "${value}"
    done
    bashio::exit.nok "DHCP settings are not coherent, fix the options above"
  fi
}

# --- Main ----------------------------------------------------------------------

AP="$( [[ "$(opt hostapd)" == "true" ]] && echo true || echo false )"

if [[ "$(opt dhcp)" == "true" ]]; then
  check_dhcp_network "${AP}"
elif [[ "${AP}" == "true" ]]; then
  bashio::log.warning "hostapd is on but dhcp is off: Wi-Fi clients will not get an address"
fi

if [[ "${AP}" == "true" ]]; then
  IFACE="$(opt hostapd_interface)"
  ADDRESS="$(opt hostapd_address)"

  if ! ip link show "${IFACE}" > /dev/null 2>&1; then
    bashio::exit.nok "Wi-Fi interface ${IFACE} not found"
  fi

  # Give the access point its address before dnsmasq starts
  bashio::log.info "Setting ${ADDRESS} on ${IFACE}..."
  ip link set "${IFACE}" down
  ip addr flush dev "${IFACE}"
  ip addr add "${ADDRESS}" dev "${IFACE}"
  ip link set "${IFACE}" up
fi

# Route Wi-Fi clients to the network, or remove rules left by a previous run
if [[ "${AP}" == "true" && "$(opt hostapd_nat)" == "true" ]]; then
  ap-nat up || bashio::log.warning "Could not set up NAT: Wi-Fi clients will not reach the network"
else
  ap-nat down || true
fi

DNS_CONFIG="/etc/dnsmasq.conf"
bashio::log.info "Configuring dnsmasq..."
tempio \
    -conf "${OPTIONS}" \
    -template /usr/share/tempio/dnsmasq.config \
    -out "${DNS_CONFIG}"

if [[ "$(opt hostapd)" == "true" ]]; then
    HOSTAPD_CONFIG="/etc/hostapd/hostapd.conf"
    bashio::log.info "Configuring hostapd..."
    mkdir -p /etc/hostapd
    tempio \
        -conf "${OPTIONS}" \
        -template /usr/share/tempio/hostapd.config \
        -out "${HOSTAPD_CONFIG}"
fi
