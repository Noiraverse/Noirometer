mod snapshot; use snapshot::*; use std::time::Instant;
#[link(name = "ntdll")] unsafe extern "system" { fn NtQuerySystemInformation(c: u32, p: *mut u8, n: u32, need: *mut u32) -> i32; }
fn main() {
    let a: Vec<String> = std::env::args().collect(); let rounds: usize = a[1].parse().unwrap();
    let mut b = vec![0u8; 1 << 20]; let mut seen = Seen::default();
    let (mut asking, mut working, mut count) = (vec![], vec![], 0);
    for i in 0..rounds {
        let t = Instant::now();
        loop { let mut need = 0;
            let r = unsafe { NtQuerySystemInformation(5, b.as_mut_ptr(), b.len() as u32, &mut need) };
            if r == 0 { break } assert_eq!(r, -1073741820); b = vec![0u8; need as usize + 262144]; }
        let q = t.elapsed().as_micros(); let t = Instant::now();
        let ps = programs_in(&b, b.as_ptr() as i64, &mut seen); let gs = groups_of(&ps);
        working.push(t.elapsed().as_micros()); asking.push(q); count = ps.len();
        if i == rounds - 1 && a.len() > 2 { for g in &gs { println!("{} x{}: {} KB, {} us", g.name, g.programs, g.memory / 1024, g.load / 10) } }
    }
    asking.sort(); working.sort();
    println!("{count} programs, Windows {} us, own work {} us", asking[rounds / 2], working[rounds / 2]);
}
