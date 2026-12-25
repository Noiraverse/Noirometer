// Rust tuned by hand: a quick hash, no list in between for names, tables made with their size known.
use std::collections::HashMap; use std::hash::{BuildHasherDefault, Hasher};
mod snapshot; use snapshot::{Group, Program, sum_of};
#[derive(Default)] struct Fx(u64);
impl Hasher for Fx { fn finish(&self) -> u64 { self.0.rotate_left(26) }
 fn write(&mut self, b: &[u8]) { for c in b.chunks(8) { let mut x = [0u8; 8]; x[..c.len()].copy_from_slice(c); self.write_u64(u64::from_le_bytes(x)) } }
 fn write_u64(&mut self, n: u64) { self.0 = (self.0.wrapping_add(n)).wrapping_mul(0xf1357aea2e62a9c5) } fn write_i64(&mut self, n: i64) { self.write_u64(n as u64) } fn write_u8(&mut self, n: u8) { self.write_u64(n as u64) } }
type M<K, V> = HashMap<K, V, BuildHasherDefault<Fx>>;
fn i64_at(b: &[u8], at: usize) -> i64 { i64::from_le_bytes(b[at..at + 8].try_into().unwrap()) }
fn main() {
    let a: Vec<String> = std::env::args().collect(); let all = std::fs::read(&a[1]).unwrap(); let rounds: u32 = a[2].parse().unwrap();
    let base = i64_at(&all, 0); let b = &all[8..]; let mut seen: M<i64, i64> = M::default(); let mut sum = 0; let mut n = 64; let t = std::time::Instant::now();
    for _ in 0..rounds {
        let mut ps = Vec::with_capacity(n); let mut times = M::with_capacity_and_hasher(n, Default::default()); let mut at = 0;
        loop { let id = i64_at(b, at + 80); let time = i64_at(b, at + 40) + i64_at(b, at + 48); let size = u16::from_le_bytes([b[at + 56], b[at + 57]]) as usize;
            let mut name = String::with_capacity(size);
            if size > 0 { let p = (i64_at(b, at + 64) - base) as usize; name.extend(char::decode_utf16(b[p..p + size].chunks_exact(2).map(|c| u16::from_le_bytes([c[0], c[1]]))).map(|c| c.unwrap_or('\u{fffd}'))) } else { name.push_str("Idle") }
            let load = time - seen.get(&id).copied().unwrap_or(time); times.insert(id, time);
            ps.push(Program { id, name, memory: i64_at(b, at + 8), time, load, threads: i32::from_le_bytes(b[at + 4..at + 8].try_into().unwrap()) });
            let next = u32::from_le_bytes(b[at..at + 4].try_into().unwrap()) as usize; if next == 0 { break } at += next; }
        seen = times; n = ps.len();
        let mut places: M<&str, usize> = M::default(); let mut gs: Vec<Group> = Vec::new();
        for p in &ps { let i = *places.entry(&p.name).or_insert_with(|| { gs.push(Group { name: p.name.clone(), ..Default::default() }); gs.len() - 1 }); let g = &mut gs[i]; g.memory += p.memory; g.load += p.load; g.programs += 1 }
        gs.sort_by_key(|g| g.memory); gs.reverse(); sum = sum_of(&ps, &gs);
    }
    println!("{sum} {}", t.elapsed().as_secs_f64() * 1e6 / rounds as f64);
}
