// The same work as snapshot.na, written the usual way in Rust.
use std::collections::HashMap;
#[derive(Default)] pub struct Program { pub id: i64, pub name: String, pub memory: i64, pub time: i64, pub load: i64, pub threads: i32 }
#[derive(Default)] pub struct Group { pub name: String, pub memory: i64, pub load: i64, pub programs: i64 }
#[derive(Default)] pub struct Seen { pub times: HashMap<i64, i64> }
fn i64_at(b: &[u8], at: usize) -> i64 { i64::from_le_bytes(b[at..at + 8].try_into().unwrap()) }
fn u32_at(b: &[u8], at: usize) -> u32 { u32::from_le_bytes(b[at..at + 4].try_into().unwrap()) }
fn u16_at(b: &[u8], at: usize) -> u16 { u16::from_le_bytes(b[at..at + 2].try_into().unwrap()) }
pub fn programs_in(b: &[u8], base: i64, seen: &mut Seen) -> Vec<Program> {
    let mut out = Vec::new(); let mut times = HashMap::new(); let mut at = 0;
    loop {
        let id = i64_at(b, at + 80);
        let time = i64_at(b, at + 40) + i64_at(b, at + 48);
        let size = u16_at(b, at + 56) as usize;
        let name = if size > 0 {
            let p = (i64_at(b, at + 64) - base) as usize;
            let units: Vec<u16> = b[p..p + size].chunks_exact(2).map(|c| u16::from_le_bytes([c[0], c[1]])).collect();
            String::from_utf16_lossy(&units)
        } else { "Idle".into() };
        let load = time - seen.times.get(&id).copied().unwrap_or(time);
        times.insert(id, time);
        out.push(Program { id, name, memory: i64_at(b, at + 8), time, load, threads: u32_at(b, at + 4) as i32 });
        let next = u32_at(b, at) as usize;
        if next == 0 { break }
        at += next;
    }
    seen.times = times; out
}
pub fn groups_of(ps: &[Program]) -> Vec<Group> {
    let mut places: HashMap<&str, usize> = HashMap::new(); let mut out: Vec<Group> = Vec::new();
    for p in ps {
        let i = *places.entry(&p.name).or_insert_with(|| { out.push(Group { name: p.name.clone(), ..Default::default() }); out.len() - 1 });
        let g = &mut out[i]; g.memory += p.memory; g.load += p.load; g.programs += 1;
    }
    out.sort_by_key(|g| g.memory); out.reverse(); out
}
pub fn sum_of(ps: &[Program], gs: &[Group]) -> i64 {
    let m = 1099511627775; let mut s = 0i64;
    for p in ps { s = s.wrapping_mul(31).wrapping_add(p.id + p.memory + p.time + p.load + p.threads as i64 + p.name.len() as i64) & m }
    for g in gs.iter().take(20) { s = s.wrapping_mul(31).wrapping_add(g.memory + g.load + g.programs + g.name.as_bytes()[0] as i64) & m }
    s
}
