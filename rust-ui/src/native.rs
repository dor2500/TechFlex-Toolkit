// Native read-only checks (idea #9): run inside the Rust process, no PowerShell start-up cost.
use sha2::{Digest, Sha256};
use std::io::Read;
use std::net::{TcpStream, ToSocketAddrs};
use std::path::{Path, PathBuf};
use std::sync::mpsc;
use std::thread;
use std::time::{Duration, Instant};
use sysinfo::{Disks, ProcessesToUpdate, System};

fn gb(b: u64) -> f64 {
    (b as f64 / 1_073_741_824.0 * 10.0).round() / 10.0
}

pub fn system_snapshot() -> Vec<String> {
    let mut sys = System::new_all();
    thread::sleep(sysinfo::MINIMUM_CPU_UPDATE_INTERVAL.max(Duration::from_millis(400)));
    sys.refresh_cpu_usage();
    let mut out = Vec::new();
    let cpu = sys.cpus().first().map(|c| c.brand().trim().to_string()).unwrap_or_default();
    out.push(format!("OS: {} | uptime {:.1} days", System::long_os_version().unwrap_or_default(), System::uptime() as f64 / 86400.0));
    out.push(format!("CPU: {} | {} logical cores | load {:.0}%", cpu, sys.cpus().len(), sys.global_cpu_usage()));
    out.push(format!(
        "RAM: {} GB used of {} GB ({:.0}%) | swap {} / {} GB",
        gb(sys.used_memory()),
        gb(sys.total_memory()),
        sys.used_memory() as f64 * 100.0 / sys.total_memory().max(1) as f64,
        gb(sys.used_swap()),
        gb(sys.total_swap())
    ));
    out
}

pub fn disks() -> Vec<String> {
    let d = Disks::new_with_refreshed_list();
    let mut out = Vec::new();
    for disk in d.list() {
        let total = disk.total_space();
        let free = disk.available_space();
        let pct_free = free as f64 * 100.0 / total.max(1) as f64;
        out.push(format!(
            "{} {} [{}] {} GB free of {} GB ({:.0}% free){}",
            disk.mount_point().display(),
            disk.name().to_string_lossy(),
            disk.file_system().to_string_lossy(),
            gb(free),
            gb(total),
            pct_free,
            if pct_free < 10.0 { "  [WARN] low space" } else { "" }
        ));
    }
    out
}

pub fn top_processes() -> Vec<String> {
    let mut sys = System::new();
    sys.refresh_processes(ProcessesToUpdate::All, true);
    thread::sleep(Duration::from_millis(800));
    sys.refresh_processes(ProcessesToUpdate::All, true);
    let cores = sys.cpus().len().max(1) as f32;
    let mut v: Vec<_> = sys.processes().values().collect();
    v.sort_by(|a, b| b.cpu_usage().partial_cmp(&a.cpu_usage()).unwrap_or(std::cmp::Ordering::Equal));
    let mut out = vec!["Top CPU:".to_string()];
    for p in v.iter().take(8) {
        out.push(format!("  {:>6.1}%  {:>7} MB  {} (pid {})", p.cpu_usage() / cores, p.memory() / 1_048_576, p.name().to_string_lossy(), p.pid()));
    }
    v.sort_by_key(|p| std::cmp::Reverse(p.memory()));
    out.push("Top RAM:".to_string());
    for p in v.iter().take(8) {
        out.push(format!("  {:>7} MB  {} (pid {})", p.memory() / 1_048_576, p.name().to_string_lossy(), p.pid()));
    }
    out
}

pub fn parse_ports(spec: &str) -> Vec<u16> {
    let mut ports = Vec::new();
    for part in spec.split(|c| c == ',' || c == ' ').filter(|s| !s.is_empty()) {
        if let Some((a, b)) = part.split_once('-') {
            if let (Ok(a), Ok(b)) = (a.trim().parse::<u16>(), b.trim().parse::<u16>()) {
                for p in a.min(b)..=a.max(b) {
                    ports.push(p);
                }
            }
        } else if let Ok(p) = part.trim().parse::<u16>() {
            ports.push(p);
        }
    }
    ports.sort_unstable();
    ports.dedup();
    ports.truncate(4096);
    ports
}

pub fn port_scan(host: &str, ports: &[u16]) -> Vec<String> {
    let started = Instant::now();
    let addr = match (host, 0u16).to_socket_addrs().ok().and_then(|mut a| a.next()) {
        Some(a) => a.ip(),
        None => return vec![format!("[ERR] Cannot resolve {}", host)],
    };
    let (tx, rx) = mpsc::channel();
    for chunk in ports.chunks(64) {
        let chunk = chunk.to_vec();
        let tx = tx.clone();
        thread::spawn(move || {
            for p in chunk {
                let open = TcpStream::connect_timeout(&(addr, p).into(), Duration::from_millis(600)).is_ok();
                let _ = tx.send((p, open));
            }
        });
    }
    drop(tx);
    let mut open: Vec<u16> = rx.into_iter().filter(|(_, o)| *o).map(|(p, _)| p).collect();
    open.sort_unstable();
    let mut out = vec![format!("{} ({}): {} ports checked in {:.1} s", host, addr, ports.len(), started.elapsed().as_secs_f32())];
    if open.is_empty() {
        out.push("  no open ports".into());
    }
    for p in open {
        out.push(format!("  [OK] {} open {}", p, port_name(p)));
    }
    out
}

fn port_name(p: u16) -> &'static str {
    match p {
        21 => "ftp",
        22 => "ssh",
        53 => "dns",
        80 => "http",
        88 => "kerberos",
        135 => "rpc",
        139 => "netbios",
        389 => "ldap",
        443 => "https",
        445 => "smb",
        515 => "lpd",
        631 => "ipp",
        1433 => "sql server",
        3389 => "rdp",
        5900 => "vnc",
        5985 => "winrm",
        8080 => "http-alt",
        9100 => "raw print",
        _ => "",
    }
}

pub fn sha256_file(path: &Path) -> Vec<String> {
    let started = Instant::now();
    let mut f = match std::fs::File::open(path) {
        Ok(f) => f,
        Err(e) => return vec![format!("[ERR] {}: {}", path.display(), e)],
    };
    let mut h = Sha256::new();
    let mut buf = vec![0u8; 1 << 20];
    let mut total: u64 = 0;
    loop {
        match f.read(&mut buf) {
            Ok(0) => break,
            Ok(n) => {
                h.update(&buf[..n]);
                total += n as u64;
            }
            Err(e) => return vec![format!("[ERR] read failed: {}", e)],
        }
    }
    let hex: String = h.finalize().iter().map(|b| format!("{:02x}", b)).collect();
    vec![
        format!("SHA-256 {}", path.display()),
        format!("  {}", hex),
        format!("  {} MB in {:.1} s", total / 1_048_576, started.elapsed().as_secs_f32()),
    ]
}

fn walk(dir: &Path, out: &mut Vec<(u64, PathBuf)>, total: &mut u64) {
    let rd = match std::fs::read_dir(dir) {
        Ok(r) => r,
        Err(_) => return,
    };
    for e in rd.flatten() {
        let ft = match e.file_type() {
            Ok(t) => t,
            Err(_) => continue,
        };
        if ft.is_symlink() {
            continue;
        }
        if ft.is_dir() {
            walk(&e.path(), out, total);
        } else if let Ok(m) = e.metadata() {
            *total += m.len();
            out.push((m.len(), e.path()));
            if out.len() > 4000 {
                out.sort_unstable_by(|a, b| b.0.cmp(&a.0));
                out.truncate(200);
            }
        }
    }
}

pub fn largest_files(root: &Path) -> Vec<String> {
    let started = Instant::now();
    let mut subdirs = Vec::new();
    let mut files: Vec<(u64, PathBuf)> = Vec::new();
    let mut total = 0u64;
    if let Ok(rd) = std::fs::read_dir(root) {
        for e in rd.flatten() {
            match e.file_type() {
                Ok(t) if t.is_dir() && !t.is_symlink() => subdirs.push(e.path()),
                Ok(t) if t.is_file() => {
                    if let Ok(m) = e.metadata() {
                        total += m.len();
                        files.push((m.len(), e.path()));
                    }
                }
                _ => {}
            }
        }
    } else {
        return vec![format!("[ERR] Cannot open {}", root.display())];
    }
    let handles: Vec<_> = subdirs
        .into_iter()
        .map(|d| {
            thread::spawn(move || {
                let mut v = Vec::new();
                let mut t = 0u64;
                walk(&d, &mut v, &mut t);
                v.sort_unstable_by(|a, b| b.0.cmp(&a.0));
                v.truncate(200);
                (v, t, d)
            })
        })
        .collect();
    let mut per_dir = Vec::new();
    for h in handles {
        if let Ok((v, t, d)) = h.join() {
            total += t;
            per_dir.push((t, d));
            files.extend(v);
        }
    }
    files.sort_unstable_by(|a, b| b.0.cmp(&a.0));
    per_dir.sort_unstable_by(|a, b| b.0.cmp(&a.0));
    let mut out = vec![format!("{}: {} GB scanned in {:.1} s", root.display(), gb(total), started.elapsed().as_secs_f32())];
    out.push("Biggest folders:".into());
    for (t, d) in per_dir.iter().take(10) {
        out.push(format!("  {:>8.1} GB  {}", gb(*t), d.display()));
    }
    out.push("Biggest files:".into());
    for (s, p) in files.iter().take(25) {
        let ext = p.extension().map(|e| e.to_string_lossy().to_lowercase()).unwrap_or_default();
        let hint = if matches!(ext.as_str(), "iso" | "exe" | "msi" | "zip" | "vhdx") { "  (installer / image - still needed?)" } else { "" };
        out.push(format!("  {:>8.2} GB  {}{}", *s as f64 / 1_073_741_824.0, p.display(), hint));
    }
    out
}

