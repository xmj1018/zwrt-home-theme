#!/usr/bin/env ucode
// ZWRT 首页数据适配层 (ucode 版)
// 提供 ubus 对象 zte.pon 的 home 方法，字段对齐 luci-app-zte-home 首页。
// 纯 /proc /sys + 标准 ubus，不依赖任何私有库，适配 CMCC/OpenWrt 精简底座。
'use strict';

import { readfile, lsdir, popen } from 'fs';
import { connect } from 'ubus';

function read_text(path) {
	let d = readfile(path);
	if (d == null)
		return null;
	return trim(replace(d, /\x00/g, ''));
}

function read_first_line(path) {
	let d = read_text(path);
	if (d == null)
		return null;
	let p = split(d, /\n/);
	return p.length ? trim(p[0]) : null;
}

function read_num(path, def) {
	let s = read_first_line(path);
	if (s == null || s == '')
		return def;
	let n = +s;
	return isNaN(n) ? def : n;
}

function exists(path) {
	return readfile(path) != null || length(lsdir(path) || []) >= 0;
}

function uptime_sec() {
	let d = read_text('/proc/uptime');
	if (!d) return 0;
	let p = split(d, /\s+/);
	return p.length ? +p[0] : 0;
}

function meminfo() {
	let r = { total_kb: 0, avail_kb: 0, free_kb: 0, buffers_kb: 0, cached_kb: 0, used_kb: 0, used_pct: 0 };
	let d = read_text('/proc/meminfo');
	if (!d) return r;
	for (let line in split(d, /\n/)) {
		let m = match(line, /^(%a[%a%d_]*):%s*(%d+)/);
		if (!m) continue;
		let kb = +m[2];
		if (m[1] == 'MemTotal') r.total_kb = kb;
		else if (m[1] == 'MemAvailable') r.avail_kb = kb;
		else if (m[1] == 'MemFree') r.free_kb = kb;
		else if (m[1] == 'Buffers') r.buffers_kb = kb;
		else if (m[1] == 'Cached') r.cached_kb = kb;
	}
	r.used_kb = max(0, r.total_kb - r.avail_kb);
	if (r.total_kb > 0) r.used_pct = int(r.used_kb * 100 / r.total_kb);
	return r;
}

function cpuinfo() {
	let cur = read_num('/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq',
		read_num('/sys/devices/system/cpu/cpufreq/policy0/scaling_cur_freq', 0));
	let mn = read_num('/sys/devices/system/cpu/cpu0/cpufreq/scaling_min_freq',
		read_num('/sys/devices/system/cpu/cpufreq/policy0/scaling_min_freq', 0));
	let mx = read_num('/sys/devices/system/cpu/cpu0/cpufreq/scaling_max_freq',
		read_num('/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq', 0));
	let gov = read_first_line('/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor')
		|| read_first_line('/sys/devices/system/cpu/cpufreq/policy0/scaling_governor') || '';
	let l1 = '0.00', l5 = '0.00', l15 = '0.00';
	let ld = read_text('/proc/loadavg');
	if (ld) {
		let m = match(ld, /^(%d%.%d+)%s+(%d%.%d+)%s+(%d%.%d+)/);
		if (m) { l1 = m[1]; l5 = m[2]; l15 = m[3]; }
	}
	return {
		cpu0_khz: cur, cpu1_khz: cur, min_khz: mn, max_khz: mx, governor: gov,
		cpu0_pct: 0, cpu1_pct: 0, total_pct: 0, sirq_pct: 0, irq_pct: 0,
		usr_pct: 0, sys_pct: 0, load1: l1, load5: l5, load15: l15
	};
}

function thermal() {
	let r = {};
	let mdeg = read_num('/sys/class/thermal/thermal_zone0/temp', null);
	if (mdeg != null && mdeg > -100000 && mdeg < 200000)
		r.soc_c = mdeg / 1000.0;
	return r;
}

function poninfo() {
	let r = { present: 0, mode: '', state: '', state_num: 0, olt_vendor: '', vendor: '',
		onu_id: '', eqd: 0, service_ready: 0 };
	// 尝试 zte-ponctl（若固件带）
	let out = null;
	try { out = popen('zte-ponctl status 2>/dev/null'); } catch (e) {}
	if (out == null) {
		try { out = popen('ponctl status 2>/dev/null'); } catch (e) {}
	}
	if (out && length(out) > 0) {
		let st = match(out, /[Ss]tate%s*[:=]%s*(%S+)/);
		if (st) r.state = st[1];
		if (match(out, /O5/)) { r.state_num = 5; r.service_ready = 1; }
		else if (match(out, /O4/)) r.state_num = 4;
		else if (match(out, /O3/)) r.state_num = 3;
		else if (match(out, /O2/)) r.state_num = 2;
		else if (match(out, /O1/)) r.state_num = 1;
		let rx = match(out, /[Rr][Xx]%s*[Pp]ower%s*[:=]%s*(%-?%d+%.?%d*)/);
		if (rx) r.rx_dbm = +rx[1];
		let tx = match(out, /[Tt][Xx]%s*[Pp]ower%s*[:=]%s*(%-?%d+%.?%d*)/);
		if (tx) r.tx_dbm = +tx[1];
		let bias = match(out, /[Bb]ias%s*[:=]%s*(%d+%.?%d*)/);
		if (bias) r.bias_ma = +bias[1];
	}
	// pon 网口存在即光模块在位
	if (readfile('/sys/class/net/pon/carrier') != null)
		r.present = 1;
	return r;
}

function ports() {
	let arr = [];
	let caps = { pon: '10G/2.5G', lan1: '2.5G', lan2: '1G', lan3: '1G', lan4: '1G', lan5: '1G' };
	for (let name in ['pon', 'lan1', 'lan2', 'lan3', 'lan4', 'lan5']) {
		let base = '/sys/class/net/' + name + '/';
		if (readfile(base + 'carrier') == null)
			continue;
		let up = read_num(base + 'carrier', 0) == 1 ? 1 : 0;
		push(arr, {
			name: name, cap: caps[name] || '1G', up: up,
			speed: up == 1 ? read_num(base + 'speed', 0) : 0,
			duplex: read_first_line(base + 'duplex') || 'unknown',
			rx_bytes: read_num(base + 'statistics/rx_bytes', 0),
			tx_bytes: read_num('/sys/class/net/' + name + '/statistics/tx_bytes', 0),
		});
	}
	return arr;
}

function appinfo() {
	let r = { available: false, total_apps: 0, clients: 0, apps: [] };
	let txt = readfile('/var/run/zte-home-stats.json');
	if (txt == null || length(txt) < 2 || length(txt) > 16384) return r;
	try {
		let obj = json(txt);
		if (obj && obj.available === true && obj.apps && length(obj.apps) > 0) {
			r.available = true;
			r.total_apps = obj.total_apps || length(obj.apps);
			r.clients = +obj.clients || 0;
			r.apps = obj.apps;
		}
	} catch (e) {}
	return r;
}

function home() {
	let m = meminfo();
	let c = cpuinfo();
	let p = poninfo();
	let up = uptime_sec();
	let model = read_first_line('/proc/device-tree/model') || '';
	return {
		ok: true,
		ts_ms: int(up * 1000),
		device: {
			compatible: read_first_line('/proc/device-tree/compatible') || '',
			model: model,
			os: 'ZWRT / OpenWrt',
			kernel: read_first_line('/proc/sys/kernel/osrelease') || '',
			uptime_sec: up,
		},
		cpu: c,
		memory: m,
		thermal: thermal(),
		pon: p,
		npu: { offload_enabled: 0, hw_offload_enabled: 0, fullcone: 0 },
		wifi: wifiinfo(),
		wan: waninfo(),
		ports: ports(),
		usb: { mounted: 0 },
		clients: { total: 0, wired: 0, wireless: 0, list: [] },
		apps: appinfo(),
		update_summary: { available: false },
	};
}

function wifiinfo() {
	let r = { woe_enabled: 0, mode: '', stas: 0, ap5_up: 0, ap24_up: 0, band24: '', band5: '' };
	try {
		let u = connect();
		let radios = u.call('network.wireless', 'status', {});
		for (let name in radios) {
			let detail = radios[name];
			let band = detail.band || (detail.config && detail.config.band) || '';
			let ifs = detail.interfaces || [];
			if (length(ifs) > 0) {
				if (band == '2g') { r.ap24_up = 1; r.band24 = (detail.config && detail.config.htmode) || ''; }
				else if (band == '5g' || band == '6g') { r.ap5_up = 1; r.band5 = (detail.config && detail.config.htmode) || ''; }
			}
		}
	} catch (e) {}
	return r;
}

function waninfo() {
	let r = { ifname: '', up: 0, rx_bytes: 0, tx_bytes: 0 };
	for (let name in ['pppoe-wan', 'wan', 'eth0']) {
		let base = '/sys/class/net/' + name + '/';
		if (readfile(base + 'carrier') != null) {
			r.ifname = name;
			r.up = read_num(base + 'carrier', 0) == 1 ? 1 : 0;
			r.rx_bytes = read_num(base + 'statistics/rx_bytes', 0);
			r.tx_bytes = read_num(base + 'statistics/tx_bytes', 0);
			break;
		}
	}
	return r;
}

const methods = {
	home: {
		call: function() { return home(); }
	}
};

return { 'zte.pon': methods };
