mod snapshot; use snapshot::*;
fn main() {
    let a: Vec<String> = std::env::args().collect();
    let all = std::fs::read(&a[1]).unwrap(); let rounds: u32 = a[2].parse().unwrap();
    let base = i64::from_le_bytes(all[..8].try_into().unwrap()); let block = &all[8..];
    let mut seen = Seen::default(); let mut sum = 0; let t = std::time::Instant::now();
    for _ in 0..rounds { let p = programs_in(block, base, &mut seen); let g = groups_of(&p); sum = sum_of(&p, &g) }
    println!("{sum} {}", t.elapsed().as_secs_f64() * 1e6 / rounds as f64);
}
