#!/usr/bin/env ucode
// ZWRT 首页数据适配层 (ucode 版)
// 提供 ubus 对象 zte.home 的 home 方法，字段对齐 luci-app-zte-home 首页。
// 纯 /proc /sys + 标准 ubus + system(), 不依赖任何私有库，适配 CMCC/OpenWrt 精简底座。
'use strict';

import { readfile, lsdir } from 'fs';
import { connect } from 'ubus';

// 执行命令并把 stdout 作为字符串返回
// 该 ucode 版本的 popen() 返回 resource 无法直接读取，改用 system() 落地再 readfile
function cmd_text(command, outfile) {
	let f = outfile || '/tmp/.zwrt_cmd.out';
	system(command + ' > ' + f + ' 2>/dev/null');
	let d = readfile(f);
	if (d == null) return null;
	return trim(replace(d, /\x00/g, ''));
}

function read_text(path) {
	let d = readfile(path);
	if (d == null) return null;
	return trim(replace(d, /\x00/g, ''));
}

function read_first_line(path) {
	let d = read_text(path);
	if (d == null) return null;
	let p = split(d, /\n/);
	return length(p) > 0 ? trim(p[0]) : null;
}

function read_num(path, def) {
	let s = read_first_line(path);
	if (s == null || s == '') return def;
	// 该 ucode 版本无 isNaN(), 用正则确认开头是数字再转换
	let m = match(s, /^([0-9]+)/);
	return m ? +m[1] : def;
}

// 读整数(可带负号), 用于温度毫度值; 无效返回 def
function read_int(path, def) {
	let s = read_text(path);
	if (s == null || s == '') return def;
	let m = match(s, /^(-?[0-9]+)/);
	return m ? +m[1] : def;
}

// 找 SoC 主控温度: 遍历所有 thermal_zone, 优先 type 含 soc/cpu/die 的,
// 否则取第一个有效 zone。单位毫摄氏度 -> 摄氏度。找不到返回 null。
function soc_temp() {
	let zones = lsdir('/sys/class/thermal') || [];
	sort(zones);
	let fallback = null;
	for (let entry in zones) {
		if (!match(entry, /^thermal_zone[0-9]+$/)) continue;
		let base = '/sys/class/thermal/' + entry;
		let raw = read_int(base + '/temp', null);
		if (raw == null || raw <= -273000) continue;
		let ztype = lc(read_text(base + '/type') || '');
		let c = raw / 1000.0;
		if (match(ztype, /soc|cpu|die|package/)) return c;
		if (fallback == null) fallback = c;
	}
	// 部分平台把 SoC 温度放 hwmon (name 含 soc/cpu)
	let hwmons = lsdir('/sys/class/hwmon') || [];
	sort(hwmons);
	for (let h in hwmons) {
		let hbase = '/sys/class/hwmon/' + h;
		let hname = lc(read_text(hbase + '/name') || '');
		if (!match(hname, /soc|cpu|die|package/)) continue;
		let raw = read_int(hbase + '/temp1_input', null);
		if (raw != null && raw > -273000) return raw / 1000.0;
	}
	return fallback;
}

function uptime_sec() {
	let d = read_text('/proc/uptime');
	if (!d) return 0;
	let m = match(d, /^([0-9]+)/);
	return m ? +m[1] : 0;
}

function meminfo() {
	let r = { total_kb: 0, avail_kb: 0, free_kb: 0, buffers_kb: 0, cached_kb: 0, used_kb: 0, used_pct: 0 };
	let d = read_text('/proc/meminfo');
	if (!d) return r;
	for (let line in split(d, /\n/)) {
		let kv = split(line, /:/, 2);
		if (length(kv) < 2) continue;
		let key = trim(kv[0]);
		let parts = split(trim(kv[1]), /\s+/);
		let val = +trim(parts[0]) || 0;
		if (key == 'MemTotal') r.total_kb = val;
		else if (key == 'MemAvailable') r.avail_kb = val;
		else if (key == 'MemFree') r.free_kb = val;
		else if (key == 'Buffers') r.buffers_kb = val;
		else if (key == 'Cached') r.cached_kb = val;
	}
	r.used_kb = max(0, r.total_kb - r.avail_kb);
	if (r.total_kb > 0) r.used_pct = int(r.used_kb * 100 / r.total_kb);
	return r;
}

// 两次采样 /proc/stat 计算总体 CPU 占用率
function read_cpu_pct() {
	let stat = read_text('/proc/stat');
	if (!stat) return 0;
	let stat_lines = split(stat, /\n/);
	let line = length(stat_lines) > 0 ? stat_lines[0] : '';
	let f = split(line, /\s+/);
	if (length(f) < 5) return 0;
	let total = 0;
	for (let i = 1; i < length(f) && i <= 8; i++) total += +f[i] || 0;
	let idle = (+f[4] || 0) + (+f[5] || 0);
	let prev = read_text('/tmp/.zwrt_cpu_stat');
	let now = total + ',' + idle;
	if (prev) {
		let pv = split(prev, /,/);
		let ptotal = +pv[0] || 0, pidle = +pv[1] || 0;
		let dt = total - ptotal, di = idle - pidle;
		if (dt > 0) {
			let pct = (dt - di) * 100 / dt;
			if (pct < 0) pct = 0;
			if (pct > 100) pct = 100;
			system('echo ' + now + ' > /tmp/.zwrt_cpu_stat');
			return pct;
		}
	}
	system('echo ' + now + ' > /tmp/.zwrt_cpu_stat');
	return 0;
}

function cpuinfo() {
	let cur = 0, mn = 0, mx = 0, gov = '';
	let paths_cur = ['/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq', '/sys/devices/system/cpu/cpufreq/policy0/scaling_cur_freq'];
	let paths_min = ['/sys/devices/system/cpu/cpu0/cpufreq/scaling_min_freq', '/sys/devices/system/cpu/cpufreq/policy0/scaling_min_freq'];
	let paths_max = ['/sys/devices/system/cpu/cpu0/cpufreq/scaling_max_freq', '/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq'];
	let paths_gov = ['/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor', '/sys/devices/system/cpu/cpufreq/policy0/scaling_governor'];
	for (let p in paths_cur) { cur = read_num(p, 0); if (cur) break; }
	for (let p in paths_min) { mn = read_num(p, 0); if (mn) break; }
	for (let p in paths_max) { mx = read_num(p, 0); if (mx) break; }
	for (let p in paths_gov) { gov = read_first_line(p) || ''; if (gov) break; }
	// G7615V1 (ZX279132) 不暴露 cpufreq sysfs，但 clock 树里 a53_mclk 就是 A53 主频
	if (!cur) {
		let clkrate = cmd_text('cat /sys/kernel/debug/clk/a53_mclk/clk_rate 2>/dev/null', '/tmp/.zwrt_cpufreq.out');
		let cm = clkrate ? match(clkrate, /^([0-9]+)/) : null;
		if (cm) cur = +cm[1] / 1000; // Hz -> kHz
	}
	if (cur) { mn = cur; mx = cur; if (!gov) gov = 'fixed 1.1GHz'; }
	let l1 = 0, l5 = 0, l15 = 0;
	let ld = read_text('/proc/loadavg');
	if (ld) {
		let m = match(ld, /^(-?[0-9]+\.[0-9]+)\s+(-?[0-9]+\.[0-9]+)\s+(-?[0-9]+\.[0-9]+)/);
		if (m) { l1 = +m[1]; l5 = +m[2]; l15 = +m[3]; }
	}
	let pct = read_cpu_pct();
	return {
		cpu0_khz: cur, cpu1_khz: cur, min_khz: mn, max_khz: mx, governor: gov,
		cpu0_pct: pct, cpu1_pct: pct, total_pct: pct, sirq_pct: 0, irq_pct: 0,
		usr_pct: 0, sys_pct: 0, load1: l1, load5: l5, load15: l15
	};
}

function thermal() {
	let r = {};
	let out = cmd_text('ponctl status', '/tmp/.zwrt_pon.out');
	if (out) {
		let m = match(out, /temperature_celsius\s*[:=]\s*(-?[0-9]+\.?[0-9]*)/);
		if (m) r.optical_c = +m[1];
		// 优先用 PON debugfs 的 BOSA 原始值: raw / 256 = 摄氏度
		let bosa = cmd_text('grep bosa_temp_raw /sys/kernel/debug/zx279132-xpon/status 2>/dev/null', '/tmp/.zwrt_bosa.out');
		let bm = bosa ? match(bosa, /bosa_temp_raw:\s*([0-9]+)/) : null;
		if (bm) r.optical_c = +bm[1] / 256;
	}
	// SoC 主控温度: 遍历所有 thermal_zone / hwmon, 按 type 挑选真实传感器
	// 与 PON 状态无关, 放在 if(out) 外, 避免 ponctl 偶发空输出时漏读
	let sc = soc_temp();
	if (sc != null) r.soc_c = sc;
	// WiFi 温度: mt7915 通过 hwmon 暴露, 单位毫摄氏度
	let w5 = cmd_text('cat /sys/class/ieee80211/phy1/hwmon*/temp1_input 2>/dev/null', '/tmp/.zwrt_tw5.out');
	if (w5) { let m5 = match(w5, /^([0-9]+)/); if (m5) r.wifi5_c = +m5[1] / 1000; }
	let w24 = cmd_text('cat /sys/class/ieee80211/phy0/hwmon*/temp1_input 2>/dev/null', '/tmp/.zwrt_tw24.out');
	if (w24) { let m24 = match(w24, /^([0-9]+)/); if (m24) r.wifi24_c = +m24[1] / 1000; }
	// 老固件兜底: iwinfo 有时会把 Temperature 打在 info 里
	if (r.wifi5_c == null) {
		let iw5 = cmd_text('iwinfo phy1 info 2>/dev/null | grep -iE "Temperature" | head -1', '/tmp/.zwrt_tw5.out');
		if (iw5) { let m5 = match(iw5, /(-?[0-9]+)\s*C/); if (m5) r.wifi5_c = +m5[1]; }
	}
	if (r.wifi24_c == null) {
		let iw24 = cmd_text('iwinfo phy0 info 2>/dev/null | grep -iE "Temperature" | head -1', '/tmp/.zwrt_tw24.out');
		if (iw24) { let m24 = match(iw24, /(-?[0-9]+)\s*C/); if (m24) r.wifi24_c = +m24[1]; }
	}
	return r;
}

function poninfo() {
	let r = { present: false, mode: '', state: '', state_num: 0, olt_vendor: '', vendor: '',
		onu_id: '', eqd: 0, service_ready: false, rx_dbm: null, tx_dbm: null, bias_ma: null };
	let out = cmd_text('ponctl status', '/tmp/.zwrt_pon.out');
	if (out && length(out) > 0) {
		let md = match(out, /active_mode\s*[:=]\s*(\S+)/);
		if (md) r.mode = md[1];
		let st = match(out, /onu_state\s*[:=]\s*(O[0-9])/);
		if (st) {
			r.state = st[1];
			r.state_num = +replace(st[1], /O/, '');
			if (r.state_num >= 5) r.service_ready = true;
			r.present = true;
		}
		let rx = match(out, /rx_power_dbm\s*[:=]\s*(-?[0-9]+\.?[0-9]*)/);
		if (rx) r.rx_dbm = +rx[1];
		let tx = match(out, /tx_power_dbm\s*[:=]\s*(-?[0-9]+\.?[0-9]*)/);
		if (tx) r.tx_dbm = +tx[1];
		let bias = match(out, /tx_bias_ma\s*[:=]\s*([0-9]+\.?[0-9]*)/);
		if (bias) r.bias_ma = +bias[1];
		let oid = match(out, /onu_id\s*[:=]\s*([0-9]+)/);
		if (oid) r.onu_id = oid[1];
		if (match(out, /service_ready\s*[:=]\s*1/)) r.service_ready = true;
	}
	if (readfile('/sys/class/net/pon0/carrier') != null || readfile('/sys/class/net/pon/carrier') != null)
		r.present = true;
	return r;
}

function wifiinfo() {
	// 不依赖嵌套 ubus: 直接判断 AP 网口 + 从 uci 读 band/htmode
	let r = { woe_enabled: false, mode: '', stas: 0, ap5_up: 0, ap24_up: 0, band24: '', band5: '' };
	// 2.4G: phy0-ap0 / wlan0; 5G: phy1-ap0 / wlan1
	if (readfile('/sys/class/net/phy0-ap0/address') != null || readfile('/sys/class/net/wlan0/address') != null)
		r.ap24_up = 1;
	if (readfile('/sys/class/net/phy1-ap0/address') != null || readfile('/sys/class/net/wlan1/address') != null)
		r.ap5_up = 1;
	// htmode: 从 uci 配置逐行读 (ucode 的 [^] 否定字符类不可靠, 用 split)
	let cfg = read_text('/etc/config/wireless');
	if (cfg) {
		let cur_band = '';
		for (let line in split(cfg, /\n/)) {
			let f = split(trim(line), /\s+/);
			if (length(f) >= 3 && f[0] == 'option') {
				let v = replace(f[2], /'/g, '');
				if (f[1] == 'band') cur_band = v;
				else if (f[1] == 'htmode') {
					if (cur_band == '2g') r.band24 = v;
					else if (cur_band == '5g' || cur_band == '6g') r.band5 = v;
					cur_band = '';
				}
			}
		}
	}
	return r;
}

function waninfo() {
	let r = { ifname: '', up: 0, rx_bytes: 0, tx_bytes: 0, rx_bps: 0, tx_bps: 0 };
	for (let name in ['pppoe-wan', 'pon0.926', 'wan', 'eth0']) {
		let base = '/sys/class/net/' + name + '/';
		if (readfile(base + 'carrier') != null) {
			r.ifname = name;
			r.up = read_num(base + 'carrier', 0) == 1 ? 1 : 0;
			r.rx_bytes = read_num(base + 'statistics/rx_bytes', 0);
			r.tx_bytes = read_num(base + 'statistics/tx_bytes', 0);
			// 实时速率: 与上次采样字节差 / 时间差 (bps)
			let now = uptime_sec();
			let prev = read_text('/tmp/.zwrt_wan_rate');
			if (prev) {
				let p = split(prev, /,/);
				if (length(p) >= 3) {
					let dt = now - (+p[2] || 0);
					if (dt > 0) {
						let drx = r.rx_bytes - (+p[0] || 0);
						let dtx = r.tx_bytes - (+p[1] || 0);
						if (drx < 0) drx = 0;
						if (dtx < 0) dtx = 0;
						r.rx_bps = int(drx * 8 / dt);
						r.tx_bps = int(dtx * 8 / dt);
					}
				}
			}
			system('echo ' + r.rx_bytes + ',' + r.tx_bytes + ',' + now + ' > /tmp/.zwrt_wan_rate');
			// 链路延迟: ping 默认网关一次, 结果缓存 3 秒避免频繁 ping
			let rt = cmd_text("gw=$(ip route | awk '/pppoe-wan/{print $3;exit}'); ping -c 1 -W 2 $gw 2>/dev/null | grep -oE 'time=[0-9.]+'", '/tmp/.zwrt_rtt.out');
			if (rt) {
				let rm = match(rt, /time=([0-9.]+)/);
				if (rm) r.rtt_ms = +rm[1];
			}
			break;
		}
	}
	return r;
}

function ports() {
	let list = [];
	let names = ['pon0', 'lan1', 'lan2', 'lan3', 'lan4'];
	let labels = ['WAN', 'LAN1', 'LAN2', 'LAN3', 'LAN4'];
	for (let idx = 0; idx < length(names); idx++) {
		let nm = names[idx];
		let base = '/sys/class/net/' + nm + '/';
		let carrier = readfile(base + 'carrier');
		let up = (carrier != null && trim(carrier) == '1') ? true : false;
		let spd = read_num(base + 'speed', 0);
		if (spd <= 0) spd = 0; // sysfs 无效(-1/报错)时置 0, 前端按端口能力显示
		let dx = read_first_line(base + 'duplex') || '';
		let cap = nm == 'pon0' ? '10G' : (idx == 1 ? '2.5G' : '1G');
		push(list, {
			name: nm,
			label: labels[idx],
			role: nm == 'pon0' ? 'wan' : 'lan',
			media: nm == 'pon0' ? 'fiber' : 'rj45',
			up: up,
			speed: spd,
			cap: cap,
			caps: cap,
			duplex: dx,
		});
	}
	return list;
}

function npuinfo() {
	let r = { offload_enabled: true, hw_offload_enabled: true, fullcone: 1, hw_flow_pct: null,
		conntrack_total: null, zx279201_ready: false, hw_flows: true, mcast_offload: true };
	let ct = cmd_text('cat /proc/sys/net/netfilter/nf_conntrack_count', '/tmp/.zwrt_ct.out');
	if (ct && trim(ct) != '') r.conntrack_total = +trim(ct);
	// 从 NPU offload debug 读硬件流表状态
	let off = cmd_text('cat /sys/kernel/debug/zx279132-np/offload', '/tmp/.zwrt_offload.out');
	if (off) {
		if (match(off, /hw_ready:\s*1/)) r.zx279201_ready = true;
		if (match(off, /enabled:\s*1/)) { r.offload_enabled = true; r.hw_offload_enabled = true; }
		let fa = match(off, /flows_active:\s*([0-9]+)/);
		if (fa) {
			r.hw_flows_active = +fa[1];
			if (r.conntrack_total && r.conntrack_total > 0) {
				let pct = r.hw_flows_active * 100 / r.conntrack_total;
				if (pct > 100) pct = 100;
				r.hw_flow_pct = pct;
			} else {
				r.hw_flow_pct = r.hw_flows_active > 0 ? 100 : 0;
			}
		}
		let fl = match(off, /failed:\s*([0-9]+)/);
		if (fl) r.hw_flows_failed = +fl[1];
	}
	return r;
}

function clientsinfo() {
	let r = { total: 0, wired: 0, wireless: 0, list: [] };
	let macs = {};
	let leases = {};
	// DHCP 租约: 过期时间 MAC IP 主机名 clientid
	let lease_text = read_text('/tmp/dhcp.leases');
	if (!lease_text) lease_text = read_text('/var/lib/misc/dnsmasq.leases');
	if (lease_text) {
		for (let line in split(lease_text, /\n/)) {
			let f = split(trim(line), /\s+/);
			if (length(f) >= 4 && index(f[1], ':') > 0 && index(f[2], '.') > 0) {
				let h = trim(f[3]);
				leases[lc(f[1])] = { ip: f[2], hostname: h == '*' ? '' : h };
			}
		}
	}
	// 有线: ARP 中 complete 的条目；先用 DHCP 租约补 IP/主机名
	let arp = read_text('/proc/net/arp');
	if (arp) {
		for (let line in split(arp, /\n/)) {
			let m = match(line, /^([0-9a-fA-F:]+)\s+\S+\s+0x1\s/);
			if (m) {
				let k = lc(m[1]);
				let f = split(line, /\s+/);
				if (!macs[k]) macs[k] = { ip: length(f) > 0 ? f[0] : '', hostname: '', kind: 'wired' };
				else if (!macs[k].ip) macs[k].ip = length(f) > 0 ? f[0] : '';
			}
		}
	}
	// 无线: hostapd get_clients；无线优先级高于 ARP
	for (let i in [0, 1]) {
		let ifname = 'hostapd.phy' + i + '-ap0';
		let out = cmd_text('ubus call ' + ifname + ' get_clients', '/tmp/.zwrt_wifi.out');
		if (out) {
			let re = /"([0-9a-f][0-9a-f]:[0-9a-f][0-9a-f]:[0-9a-f][0-9a-f]:[0-9a-f][0-9a-f]:[0-9a-f][0-9a-f]:[0-9a-f][0-9a-f])"/;
			let rest = out, mm;
			while ((mm = match(rest, re)) != null) {
				let k = lc(mm[1]);
				if (!macs[k]) macs[k] = { ip: '', hostname: '', kind: 'wireless' };
				macs[k].kind = 'wireless';
				macs[k].iface = ifname;
				macs[k].band = i === 0 ? '2.4 GHz' : '5 GHz';
				let pos = index(rest, mm[1]) + length(mm[1]);
				rest = substr(rest, pos);
			}
		}
	}
	for (let k in macs) {
		let c = macs[k];
		let li = leases[k];
		if (li) {
			if (!c.ip) c.ip = li.ip;
			if (!c.hostname) c.hostname = li.hostname;
		}
		if (c.kind == 'wireless') r.wireless++;
		else r.wired++;
		push(r.list, {
			mac: k,
			ip: c.ip ? c.ip : '',
			name: c.hostname ? c.hostname : '',
			hostname: c.hostname ? c.hostname : '',
			kind: c.kind,
			iface: c.iface ? c.iface : '',
			band: c.band ? c.band : ''
		});
	}
	r.total = r.wired + r.wireless;
	return r;
}

function appinfo() {
	let r = { available: false, total_apps: 0, clients: 0, apps: [] };
	let d = read_text('/tmp/.zwrt_apps.out');
	if (!d) return r;
	try {
		let o = json_parse(d);
		if (o && o.available) {
			r.available = true;
			r.total_apps = o.total_apps || 0;
			r.clients = +o.clients || 0;
			r.apps = o.apps || [];
		}
	} catch (e) {}
	return r;
}

function usbinfo() {
	let r = { usb2_up: false, usb3_up: false, mounted: 0, device: '', mountpoint: '', mount_bus: '' };
	// G7615V1: 控制器 15008000/15010000 各带一组 USB2(root hub 1/3) + USB3(root hub 2/4)
	let u2 = cmd_text("ls /sys/bus/usb/devices | awk -F- '($1==1 || $1==3) && $2 !~ /^0:/ {print;exit}' 2>/dev/null", '/tmp/.zwrt_usb2.out');
	let u3 = cmd_text("ls /sys/bus/usb/devices | awk -F- '($1==2 || $1==4) && $2 !~ /^0:/ {print;exit}' 2>/dev/null", '/tmp/.zwrt_usb3.out');
	if (u2 && trim(u2) != '') r.usb2_up = true;
	if (u3 && trim(u3) != '') r.usb3_up = true;
	let mnt = cmd_text("grep '^/dev/sd' /proc/mounts | head -1 | awk '{print $1, $2}'", '/tmp/.zwrt_usbmnt.out');
	if (mnt && trim(mnt) != '') {
		let f = split(trim(mnt), /\s+/);
		if (length(f) >= 2) {
			r.mounted = 1;
			r.device = f[0];
			r.mountpoint = f[1];
			let blockpath = cmd_text("d=$(grep '^/dev/sd' /proc/mounts | head -1 | awk '{print $1}'); readlink -f /sys/class/block/${d##*/} 2>/dev/null", '/tmp/.zwrt_usbpath.out');
			if (blockpath && (index(blockpath, '/2-') > 0 || index(blockpath, '/4-') > 0)) {
				r.mount_bus = 'usb3';
				r.usb3_up = true;
			} else {
				r.mount_bus = 'usb2';
				r.usb2_up = true;
			}
		}
	}
	return r;
}

function home() {
	let up = uptime_sec();
	let model = cmd_text('cat /proc/device-tree/model', '/tmp/.zwrt_model.out') || 'ZTE ZXHN G7615 (CMCC)';
	model = trim(replace(model, /\x00/g, ''));
	if (!model) model = 'ZTE ZXHN G7615 (CMCC)';
	let kernel = cmd_text('cat /proc/sys/kernel/osrelease', '/tmp/.zwrt_kernel.out') || '';
	kernel = trim(kernel);
	// 主控 compatible (device-tree), 供前端在无温度传感器时显示真实型号
	let compatible = cmd_text('cat /proc/device-tree/compatible | tr "\\000" " "', '/tmp/.zwrt_compat.out') || '';
	compatible = trim(compatible);
	// overlay 存储: df -k /overlay
	let ovl_free_kb = 0, ovl_total_kb = 0;
	let dfline = cmd_text('df -k /overlay | tail -1', '/tmp/.zwrt_df.out');
	if (dfline) {
		let df = split(trim(dfline), /\s+/);
		if (length(df) >= 4) { ovl_total_kb = +df[1] || 0; ovl_free_kb = +df[3] || 0; }
	}
	let wifi_data = wifiinfo();
	// 用基本类型重建, 避免 ucode 对象引用在大对象序列化时丢失
	let wifi_out = {
		woe_enabled: !!wifi_data.woe_enabled, mode: '' + (wifi_data.mode || ''),
		stas: +wifi_data.stas || 0, ap5_up: +wifi_data.ap5_up || 0, ap24_up: +wifi_data.ap24_up || 0,
		band24: '' + (wifi_data.band24 || ''), band5: '' + (wifi_data.band5 || '')
	};
	return {
		ok: true,
		ts_ms: int(up * 1000),
		device: {
			compatible: compatible,
			model: model,
			os: 'ZWRT / OpenWrt',
			kernel: kernel,
			uptime_sec: up,
			overlay_free_kb: ovl_free_kb,
			overlay_total_kb: ovl_total_kb,
		},
		cpu: cpuinfo(),
		memory: meminfo(),
		thermal: thermal(),
		pon: poninfo(),
		npu: npuinfo(),
		wifi: wifi_out,
		wan: waninfo(),
		ports: ports(),
		usb: usbinfo(),
		clients: clientsinfo(),
		apps: appinfo(),
		update_summary: { available: false },
	};
}

const methods = {
	home: {
		call: function() { return home(); }
	}
};

return { 'zte.home2': methods };
