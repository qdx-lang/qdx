use std::arch::x86_64::*;
use std::cmp::Ordering;
use std::collections::{BTreeMap, HashMap};
use std::hash::{BuildHasherDefault, Hasher};
use std::hint::black_box as bb;
use std::rc::Rc;

const K: u64 = 0x517cc1b727220a95;
#[derive(Clone)] struct Fast(u64);
impl Default for Fast { fn default() -> Self { Fast(0x9e3779b97f4a7c15) } }
fn mix(s: u64, w: u64) -> u64 { (s.rotate_left(5) ^ w).wrapping_mul(K) }
fn finish(s: u64) -> u64 { let a = (s ^ (s >> 30)).wrapping_mul(0xbf58476d1ce4e5b9); let b = (a ^ (a >> 27)).wrapping_mul(0x94d049bb133111eb); b ^ (b >> 31) }
fn mix_bytes(s: u64, d: &[u8]) -> u64 {
  let mut s = mix(s, d.len() as u64); let mut c = d.chunks_exact(8);
  for w in &mut c { s = mix(s, u64::from_le_bytes(w.try_into().unwrap())) }
  let mut r = c.remainder();
  if r.len() >= 4 { s = mix(s, u32::from_le_bytes(r[..4].try_into().unwrap()) as u64); r = &r[4..] }
  if r.len() >= 2 { s = mix(s, u16::from_le_bytes(r[..2].try_into().unwrap()) as u64); r = &r[2..] }
  if r.len() == 1 { s = mix(s, r[0] as u64) }
  s
}
impl Hasher for Fast {
  fn write(&mut self, d: &[u8]) { self.0 = mix_bytes(self.0, d) }
  fn write_u8(&mut self, _: u8) {}
  fn write_i64(&mut self, v: i64) { self.0 = mix(self.0, v as u64) }
  fn finish(&self) -> u64 { finish(self.0) }
}

trait Key: Copy + Eq + Ord + std::hash::Hash { fn h(&self) -> u64; }
impl Key for i64 { fn h(&self) -> u64 { finish(mix(0x9e3779b97f4a7c15, *self as u64)) } }
impl Key for &'static str { fn h(&self) -> u64 { finish(mix_bytes(0x9e3779b97f4a7c15, self.as_bytes())) } }

trait Table<Q: Key>: Clone { fn new() -> Self; fn put(&mut self, k: Q, v: i64); fn find(&self, k: &Q) -> Option<i64>; fn drop_key(&mut self, k: &Q); fn walk(&self) -> i64; }

impl<Q: Key> Table<Q> for HashMap<Q, i64> { fn new() -> Self { HashMap::new() } fn put(&mut self, k: Q, v: i64) { self.insert(k, v); } fn find(&self, k: &Q) -> Option<i64> { self.get(k).copied() } fn drop_key(&mut self, k: &Q) { self.remove(k); } fn walk(&self) -> i64 { self.values().sum() } }
type Same<Q> = HashMap<Q, i64, BuildHasherDefault<Fast>>;
impl<Q: Key> Table<Q> for Same<Q> { fn new() -> Self { HashMap::default() } fn put(&mut self, k: Q, v: i64) { self.insert(k, v); } fn find(&self, k: &Q) -> Option<i64> { self.get(k).copied() } fn drop_key(&mut self, k: &Q) { self.remove(k); } fn walk(&self) -> i64 { self.values().sum() } }
impl<Q: Key> Table<Q> for BTreeMap<Q, i64> { fn new() -> Self { BTreeMap::new() } fn put(&mut self, k: Q, v: i64) { self.insert(k, v); } fn find(&self, k: &Q) -> Option<i64> { self.get(k).copied() } fn drop_key(&mut self, k: &Q) { self.remove(k); } fn walk(&self) -> i64 { self.values().sum() } }

#[derive(Clone)] struct Entry<Q> { hash: u64, key: Q, value: i64, alive: bool }

// The Map of std/collections/map, with its entries side by side.
#[derive(Clone)] struct Plain<Q> { slots: Vec<Entry<Q>>, buckets: Vec<i64>, count: usize }
impl<Q: Key> Plain<Q> {
  fn spot(&self, h: u64, k: &Q) -> Option<usize> {
    if self.buckets.is_empty() { return None } let mask = self.buckets.len() - 1; let mut p = h as usize & mask;
    loop { let s = self.buckets[p]; if s == 0 { return None } if s > 0 { let e = &self.slots[s as usize - 1]; if e.hash == h && e.key == *k { return Some(p) } } p = (p + 1) & mask }
  }
  fn rebuild(&mut self, cap: usize) {
    self.slots.retain(|e| e.alive); self.buckets = vec![0; cap];
    for (i, e) in self.slots.iter().enumerate() { let mut p = e.hash as usize & (cap - 1); while self.buckets[p] != 0 { p = (p + 1) & (cap - 1) } self.buckets[p] = i as i64 + 1 }
  }
}
impl<Q: Key> Table<Q> for Plain<Q> {
  fn new() -> Self { Plain { slots: vec![], buckets: vec![], count: 0 } }
  fn put(&mut self, k: Q, v: i64) {
    let h = k.h(); if let Some(p) = self.spot(h, &k) { let s = self.buckets[p] as usize - 1; self.slots[s].value = v; return }
    let cap = self.buckets.len();
    if cap == 0 { self.rebuild(8) } else if self.slots.len() + 1 > cap * 3 / 4 { self.rebuild(if (self.count + 1) * 2 > cap * 3 / 4 { cap * 2 } else { cap }) }
    let mask = self.buckets.len() - 1; let mut p = h as usize & mask; while self.buckets[p] > 0 { p = (p + 1) & mask }
    self.slots.push(Entry { hash: h, key: k, value: v, alive: true }); self.buckets[p] = self.slots.len() as i64; self.count += 1;
  }
  fn find(&self, k: &Q) -> Option<i64> { self.spot(k.h(), k).map(|p| self.slots[self.buckets[p] as usize - 1].value) }
  fn drop_key(&mut self, k: &Q) { if let Some(p) = self.spot(k.h(), k) { let s = self.buckets[p] as usize - 1; self.slots[s].alive = false; self.buckets[p] = -1; self.count -= 1 } }
  fn walk(&self) -> i64 { self.slots.iter().filter(|e| e.alive).map(|e| e.value).sum() }
}

// Each bucket is the upper half of the hash beside the number of the entry. 0 is empty and 1 is removed.
#[derive(Clone)] struct Tagged<Q> { slots: Vec<Entry<Q>>, buckets: Vec<u64>, count: usize }
const TAG: u64 = 0xFFFFFFFF00000000;
impl<Q: Key> Tagged<Q> {
  fn spot(&self, h: u64, k: &Q) -> Option<usize> {
    if self.buckets.is_empty() { return None } let mask = self.buckets.len() - 1; let mut p = h as usize & mask;
    loop { let b = self.buckets[p]; if b == 0 { return None } if (b ^ h) & TAG == 0 && b as u32 > 1 && self.slots[b as u32 as usize - 2].key == *k { return Some(p) } p = (p + 1) & mask }
  }
  fn rebuild(&mut self, cap: usize) {
    self.slots.retain(|e| e.alive); self.buckets = vec![0; cap];
    for (i, e) in self.slots.iter().enumerate() { let mut p = e.hash as usize & (cap - 1); while self.buckets[p] != 0 { p = (p + 1) & (cap - 1) } self.buckets[p] = e.hash & TAG | (i as u64 + 2) }
  }
}
impl<Q: Key> Table<Q> for Tagged<Q> {
  fn new() -> Self { Tagged { slots: vec![], buckets: vec![], count: 0 } }
  fn put(&mut self, k: Q, v: i64) {
    let h = k.h(); if let Some(p) = self.spot(h, &k) { let s = self.buckets[p] as u32 as usize - 2; self.slots[s].value = v; return }
    let cap = self.buckets.len();
    if cap == 0 { self.rebuild(8) } else if self.slots.len() + 1 > cap * 3 / 4 { self.rebuild(if (self.count + 1) * 2 > cap * 3 / 4 { cap * 2 } else { cap }) }
    let mask = self.buckets.len() - 1; let mut p = h as usize & mask; while self.buckets[p] > 1 { p = (p + 1) & mask }
    self.slots.push(Entry { hash: h, key: k, value: v, alive: true }); self.buckets[p] = h & TAG | (self.slots.len() as u64 + 1); self.count += 1;
  }
  fn find(&self, k: &Q) -> Option<i64> { self.spot(k.h(), k).map(|p| self.slots[self.buckets[p] as u32 as usize - 2].value) }
  fn drop_key(&mut self, k: &Q) { if let Some(p) = self.spot(k.h(), k) { let s = self.buckets[p] as u32 as usize - 2; self.slots[s].alive = false; self.buckets[p] = 1; self.count -= 1 } }
  fn walk(&self) -> i64 { self.slots.iter().filter(|e| e.alive).map(|e| e.value).sum() }
}

// Seven bits of the hash for each bucket, compared 32 at a time, and the number of the entry in a second table.
#[derive(Clone)] struct Grouped<Q> { slots: Vec<Entry<Q>>, marks: Vec<u8>, numbers: Vec<u32>, count: usize }
const EMPTY: u8 = 0x80; const GONE: u8 = 0xFE; const WIDE: usize = 32;
impl<Q: Key> Grouped<Q> {
  fn spot(&self, h: u64, k: &Q) -> Option<usize> {
    if self.numbers.is_empty() { return None } let mask = self.numbers.len() - 1; let mut p = h as usize & mask;
    unsafe { let want = _mm256_set1_epi8((h >> 57) as i8); let none = _mm256_set1_epi8(EMPTY as i8);
      loop {
        let g = _mm256_loadu_si256(self.marks.as_ptr().add(p) as *const __m256i);
        let mut hits = _mm256_movemask_epi8(_mm256_cmpeq_epi8(g, want)) as u32;
        while hits != 0 { let q = (p + hits.trailing_zeros() as usize) & mask; if self.slots[self.numbers[q] as usize].key == *k { return Some(q) } hits &= hits - 1 }
        if _mm256_movemask_epi8(_mm256_cmpeq_epi8(g, none)) != 0 { return None }
        p = (p + WIDE) & mask
      } }
  }
  fn free(&self, h: u64) -> usize { let mask = self.numbers.len() - 1; let mut p = h as usize & mask; while self.marks[p] < 0x80 { p = (p + 1) & mask } p }
  fn mark(&mut self, p: usize, m: u8) { let cap = self.numbers.len(); self.marks[p] = m; let mut q = p + cap; while q < cap + WIDE { self.marks[q] = m; q += cap } }
  fn rebuild(&mut self, cap: usize) {
    self.slots.retain(|e| e.alive); self.numbers = vec![0; cap]; self.marks = vec![EMPTY; cap + WIDE];
    for i in 0..self.slots.len() { let h = self.slots[i].hash; let p = self.free(h); self.mark(p, (h >> 57) as u8); self.numbers[p] = i as u32 }
  }
}
impl<Q: Key> Table<Q> for Grouped<Q> {
  fn new() -> Self { Grouped { slots: vec![], marks: vec![], numbers: vec![], count: 0 } }
  fn put(&mut self, k: Q, v: i64) {
    let h = k.h(); if let Some(p) = self.spot(h, &k) { let s = self.numbers[p] as usize; self.slots[s].value = v; return }
    let cap = self.numbers.len();
    if cap == 0 { self.rebuild(8) } else if self.slots.len() + 1 > cap * 7 / 8 { self.rebuild(if (self.count + 1) * 2 > cap * 7 / 8 { cap * 2 } else { cap }) }
    let p = self.free(h); self.mark(p, (h >> 57) as u8); self.numbers[p] = self.slots.len() as u32; self.slots.push(Entry { hash: h, key: k, value: v, alive: true }); self.count += 1;
  }
  fn find(&self, k: &Q) -> Option<i64> { self.spot(k.h(), k).map(|p| self.slots[self.numbers[p] as usize].value) }
  fn drop_key(&mut self, k: &Q) { if let Some(p) = self.spot(k.h(), k) { let s = self.numbers[p] as usize; self.slots[s].alive = false; self.mark(p, GONE); self.count -= 1 } }
  fn walk(&self) -> i64 { self.slots.iter().filter(|e| e.alive).map(|e| e.value).sum() }
}

// The numbers of entries in 1, 2 or 4 bytes each, by the size of the table, as `dict` in Python has them.
#[derive(Clone)] enum Numbers { One(Vec<u8>), Two(Vec<u16>), Four(Vec<u32>) }
trait Counts: Clone { fn sized(cap: usize) -> Self; fn len(&self) -> usize; fn at(&self, i: usize) -> usize; fn set(&mut self, i: usize, n: usize); }
impl Counts for Vec<u32> {
  fn sized(cap: usize) -> Self { vec![0; cap] }
  #[inline(always)] fn len(&self) -> usize { Vec::len(self) }
  #[inline(always)] fn at(&self, i: usize) -> usize { self[i] as usize }
  #[inline(always)] fn set(&mut self, i: usize, n: usize) { self[i] = n as u32 }
}
impl Counts for Numbers {
  fn sized(cap: usize) -> Numbers { if cap <= 256 { Numbers::One(vec![0; cap]) } else if cap <= 65536 { Numbers::Two(vec![0; cap]) } else { Numbers::Four(vec![0; cap]) } }
  #[inline(always)] fn len(&self) -> usize { match self { Numbers::One(v) => v.len(), Numbers::Two(v) => v.len(), Numbers::Four(v) => v.len() } }
  #[inline(always)] fn at(&self, i: usize) -> usize { match self { Numbers::One(v) => v[i] as usize, Numbers::Two(v) => v[i] as usize, Numbers::Four(v) => v[i] as usize } }
  #[inline(always)] fn set(&mut self, i: usize, n: usize) { match self { Numbers::One(v) => v[i] = n as u8, Numbers::Two(v) => v[i] = n as u16, Numbers::Four(v) => v[i] = n as u32 } }
}

// Grouped, with the numbers held as N. When APART, a lookup reads only the keys and values, and the hashes lie in a table of their own for growing.
#[derive(Clone)] struct Split<Q, N, const APART: bool> { entries: Vec<Entry<Q>>, pairs: Vec<(Q, i64)>, hashes: Vec<u64>, gone: Vec<bool>, marks: Vec<u8>, numbers: N, count: usize }
impl<Q: Key, N: Counts, const APART: bool> Split<Q, N, APART> {
  #[inline(always)] fn key(&self, i: usize) -> &Q { if APART { &self.pairs[i].0 } else { &self.entries[i].key } }
  #[inline(always)] fn used(&self) -> usize { if APART { self.pairs.len() } else { self.entries.len() } }
  #[inline(always)] fn spot(&self, h: u64, k: &Q) -> Option<usize> {
    let cap = self.numbers.len(); if cap == 0 { return None } let mask = cap - 1; let mut p = h as usize & mask;
    unsafe { let want = _mm256_set1_epi8((h >> 57) as i8); let none = _mm256_set1_epi8(EMPTY as i8);
      loop {
        let g = _mm256_loadu_si256(self.marks.as_ptr().add(p) as *const __m256i);
        let mut hits = _mm256_movemask_epi8(_mm256_cmpeq_epi8(g, want)) as u32;
        while hits != 0 { let q = (p + hits.trailing_zeros() as usize) & mask; let i = self.numbers.at(q); if *self.key(i) == *k { return Some(q) } hits &= hits - 1 }
        if _mm256_movemask_epi8(_mm256_cmpeq_epi8(g, none)) != 0 { return None }
        p = (p + WIDE) & mask
      } }
  }
  fn free(&self, h: u64) -> usize { let mask = self.numbers.len() - 1; let mut p = h as usize & mask; while self.marks[p] < 0x80 { p = (p + 1) & mask } p }
  fn mark(&mut self, p: usize, m: u8) { let cap = self.numbers.len(); self.marks[p] = m; let mut q = p + cap; while q < cap + WIDE { self.marks[q] = m; q += cap } }
  fn rebuild(&mut self, cap: usize) {
    if APART { if self.count != self.pairs.len() { let g = &self.gone; let mut i = 0; self.pairs.retain(|_| { i += 1; !g[i - 1] }); i = 0; self.hashes.retain(|_| { i += 1; !g[i - 1] }); self.gone.clear() } } else { self.entries.retain(|e| e.alive) }
    self.numbers = N::sized(cap); self.marks = vec![EMPTY; cap + WIDE];
    for i in 0..self.used() { let h = if APART { self.hashes[i] } else { self.entries[i].hash }; let p = self.free(h); self.mark(p, (h >> 57) as u8); self.numbers.set(p, i) }
  }
}
impl<Q: Key, N: Counts, const APART: bool> Table<Q> for Split<Q, N, APART> {
  fn new() -> Self { Split { entries: vec![], pairs: vec![], hashes: vec![], gone: vec![], marks: vec![], numbers: N::sized(0), count: 0 } }
  fn put(&mut self, k: Q, v: i64) {
    let h = k.h(); if let Some(p) = self.spot(h, &k) { let i = self.numbers.at(p); if APART { self.pairs[i].1 = v } else { self.entries[i].value = v } return }
    let cap = self.numbers.len();
    if cap == 0 { self.rebuild(8) } else if self.used() + 1 > cap * 7 / 8 { self.rebuild(if (self.count + 1) * 2 > cap * 7 / 8 { cap * 2 } else { cap }) }
    let p = self.free(h); self.mark(p, (h >> 57) as u8); let i = self.used(); self.numbers.set(p, i);
    if APART { self.pairs.push((k, v)); self.hashes.push(h); if !self.gone.is_empty() { self.gone.push(false) } } else { self.entries.push(Entry { hash: h, key: k, value: v, alive: true }) }
    self.count += 1;
  }
  fn find(&self, k: &Q) -> Option<i64> { self.spot(k.h(), k).map(|p| { let i = self.numbers.at(p); if APART { self.pairs[i].1 } else { self.entries[i].value } }) }
  fn drop_key(&mut self, k: &Q) { if let Some(p) = self.spot(k.h(), k) { let i = self.numbers.at(p); if APART { if self.gone.is_empty() { self.gone = vec![false; self.pairs.len()] } self.gone[i] = true } else { self.entries[i].alive = false } self.mark(p, GONE); self.count -= 1 } }
  fn walk(&self) -> i64 { if !APART { self.entries.iter().filter(|e| e.alive).map(|e| e.value).sum() } else if self.gone.is_empty() { self.pairs.iter().map(|e| e.1).sum() } else { self.pairs.iter().zip(&self.gone).filter(|e| !e.1).map(|e| e.0.1).sum() } }
}

// The tree of std/collections/ordered_map. Every change copies the nodes on its way.
#[derive(Clone)] struct Tree<Q>(Option<Rc<Knot<Q>>>);
struct Knot<Q> { key: Q, value: i64, height: i64, left: Tree<Q>, right: Tree<Q> }
impl<Q: Key> Tree<Q> {
  fn high(&self) -> i64 { self.0.as_ref().map_or(0, |n| n.height) }
  fn join(key: Q, value: i64, left: Tree<Q>, right: Tree<Q>) -> Tree<Q> { Tree(Some(Rc::new(Knot { key, value, height: left.high().max(right.high()) + 1, left, right }))) }
  fn balance(key: Q, value: i64, left: Tree<Q>, right: Tree<Q>) -> Tree<Q> {
    if left.high() > right.high() + 1 {
      let l = left.0.unwrap(); if l.left.high() >= l.right.high() { return Tree::join(l.key, l.value, l.left.clone(), Tree::join(key, value, l.right.clone(), right)) }
      let m = l.right.0.as_ref().unwrap(); return Tree::join(m.key, m.value, Tree::join(l.key, l.value, l.left.clone(), m.left.clone()), Tree::join(key, value, m.right.clone(), right))
    }
    if right.high() > left.high() + 1 {
      let r = right.0.unwrap(); if r.right.high() >= r.left.high() { return Tree::join(r.key, r.value, Tree::join(key, value, left, r.left.clone()), r.right.clone()) }
      let m = r.left.0.as_ref().unwrap(); return Tree::join(m.key, m.value, Tree::join(key, value, left, m.left.clone()), Tree::join(r.key, r.value, m.right.clone(), r.right.clone()))
    }
    Tree::join(key, value, left, right)
  }
  fn with(&self, k: Q, v: i64) -> Tree<Q> {
    match &self.0 { None => Tree::join(k, v, Tree(None), Tree(None)), Some(n) => match k.cmp(&n.key) {
      Ordering::Less => Tree::balance(n.key, n.value, n.left.with(k, v), n.right.clone()),
      Ordering::Greater => Tree::balance(n.key, n.value, n.left.clone(), n.right.with(k, v)),
      Ordering::Equal => Tree(Some(Rc::new(Knot { key: k, value: v, height: n.height, left: n.left.clone(), right: n.right.clone() }))) } }
  }
}
impl<Q: Key> Table<Q> for Tree<Q> {
  fn new() -> Self { Tree(None) } fn put(&mut self, k: Q, v: i64) { *self = self.with(k, v) }
  fn find(&self, k: &Q) -> Option<i64> { let mut at = self; while let Some(n) = &at.0 { match k.cmp(&n.key) { Ordering::Less => at = &n.left, Ordering::Greater => at = &n.right, Ordering::Equal => return Some(n.value) } } None }
  fn drop_key(&mut self, _: &Q) { panic!("not measured") } fn walk(&self) -> i64 { match &self.0 { None => 0, Some(n) => n.left.walk() + n.value + n.right.walk() } }
}

// A B-tree whose nodes are shared. A change copies the nodes on its way only when something else holds them.
const FULL: usize = 16;
#[derive(Clone)] struct Page<Q> { keys: Vec<Q>, values: Vec<i64>, below: Vec<Rc<Page<Q>>> }
#[derive(Clone)] struct Shared<Q>(Rc<Page<Q>>);
impl<Q: Key> Page<Q> {
  fn sized() -> Page<Q> { Page { keys: Vec::with_capacity(FULL), values: Vec::with_capacity(FULL), below: vec![] } }
  fn place(&self, k: &Q) -> Result<usize, usize> { let mut i = 0; while i < self.keys.len() { match k.cmp(&self.keys[i]) { Ordering::Greater => i += 1, Ordering::Equal => return Ok(i), Ordering::Less => return Err(i) } } Err(i) }
  fn put(page: &mut Rc<Page<Q>>, k: Q, v: i64) -> Option<(Q, i64, Rc<Page<Q>>)> {
    let p = Rc::make_mut(page);
    match p.place(&k) { Ok(i) => { p.values[i] = v; return None }
      Err(i) => if p.below.is_empty() { p.keys.insert(i, k); p.values.insert(i, v) } else if let Some((k, v, right)) = Page::put(&mut p.below[i], k, v) { p.keys.insert(i, k); p.values.insert(i, v); p.below.insert(i + 1, right) } }
    if p.keys.len() < FULL { return None }
    let half = FULL / 2; let mut right = Page::sized(); right.keys.extend(p.keys.drain(half + 1..)); right.values.extend(p.values.drain(half + 1..));
    if !p.below.is_empty() { right.below = Vec::with_capacity(FULL + 1); right.below.extend(p.below.drain(half + 1..)) }
    Some((p.keys.pop().unwrap(), p.values.pop().unwrap(), Rc::new(right)))
  }
  fn sum(&self) -> i64 { self.values.iter().sum::<i64>() + self.below.iter().map(|b| b.sum()).sum::<i64>() }
}
impl<Q: Key> Table<Q> for Shared<Q> {
  fn new() -> Self { Shared(Rc::new(Page::sized())) }
  fn put(&mut self, k: Q, v: i64) { if let Some((k, v, right)) = Page::put(&mut self.0, k, v) { let mut top = Page::sized(); top.keys.push(k); top.values.push(v); top.below = Vec::with_capacity(FULL + 1); top.below.push(self.0.clone()); top.below.push(right); self.0 = Rc::new(top) } }
  fn find(&self, k: &Q) -> Option<i64> { let mut p = &self.0; loop { match p.place(k) { Ok(i) => return Some(p.values[i]), Err(i) => if p.below.is_empty() { return None } else { p = &p.below[i] } } } }
  fn drop_key(&mut self, _: &Q) { panic!("not measured") } fn walk(&self) -> i64 { self.0.sum() }
}

fn shuffled(n: i64, seed: i64) -> Vec<i64> {
  let mut v: Vec<i64> = (0..n).collect(); let mut s = seed;
  for i in (1..n).rev() { s = (s.wrapping_mul(1103515245) + 12345) & 0x7FFFFFFF; v.swap(i as usize, ((s >> 8) % (i + 1)) as usize) } v
}
#[inline(never)] fn build<Q: Key, T: Table<Q>>(keys: &[Q]) -> T { let mut m = T::new(); for (i, k) in keys.iter().enumerate() { m.put(*k, i as i64) } m }
#[inline(never)] fn look<Q: Key, T: Table<Q>>(m: &T, keys: &[Q]) -> i64 { let mut s = 0; for k in keys { s += m.find(k).unwrap_or(1) } s }
#[inline(never)] fn empty<Q: Key, T: Table<Q>>(mut m: T, keys: &[Q]) -> T { for k in keys { m.drop_key(k) } m }
fn again(k: i64, once: &dyn Fn(i64) -> i64) -> i64 { let mut s = 0i64; for r in 0..k { s = s.wrapping_add(once(r)) } s }

fn run<Q: Key, T: Table<Q>>(op: &str, k: i64, keys: Vec<Q>, asked: Vec<Q>, absent: Vec<Q>) -> i64 {
  let m: T = build(&keys);
  match op {
    "none" => again(k, &|r| r & 1),
    "build" => again(k, &|r| { let t: T = build(bb(&keys)); bb(&t); r }),
    "find" => again(k, &|r| look(bb(&m), bb(&asked)) + r),
    "miss" => again(k, &|r| look(bb(&m), bb(&absent)) + r),
    "walk" => again(k, &|r| bb(&m).walk() + r),
    "build and remove" => again(k, &|r| { let t: T = empty(build(bb(&keys)), bb(&asked)); bb(&t); r }),
    "change a copy" => again(k, &|r| { let mut t = bb(&m).clone(); t.put(asked[r as usize % asked.len()], r); bb(&t); r }),
    _ => panic!("unknown"),
  }
}
fn by_kind<Q: Key>(kind: &str, op: &str, k: i64, keys: Vec<Q>, asked: Vec<Q>, absent: Vec<Q>) -> i64 {
  match kind {
    "std" => run::<Q, HashMap<Q, i64>>(op, k, keys, asked, absent),
    "same hash" => run::<Q, Same<Q>>(op, k, keys, asked, absent),
    "btree" => run::<Q, BTreeMap<Q, i64>>(op, k, keys, asked, absent),
    "tree" => run::<Q, Tree<Q>>(op, k, keys, asked, absent),
    "shared btree" => run::<Q, Shared<Q>>(op, k, keys, asked, absent),
    "plain" => run::<Q, Plain<Q>>(op, k, keys, asked, absent),
    "tagged" => run::<Q, Tagged<Q>>(op, k, keys, asked, absent),
    "narrow" => run::<Q, Split<Q, Numbers, false>>(op, k, keys, asked, absent),
    "apart" => run::<Q, Split<Q, Vec<u32>, true>>(op, k, keys, asked, absent),
    "grouped" => run::<Q, Grouped<Q>>(op, k, keys, asked, absent),
    _ => panic!("unknown"),
  }
}
fn named(v: Vec<i64>) -> Vec<&'static str> { v.into_iter().map(|i| &*Box::leak(format!("name_{}_of@compiler/check", i * 7919).into_boxed_str())).collect() }
fn main() {
  let a: Vec<String> = std::env::args().collect(); let n: i64 = a[4].parse().unwrap(); let k: i64 = a[5].parse().unwrap();
  let (keys, asked) = (shuffled(n, 42), shuffled(n, 7)); let absent: Vec<i64> = asked.iter().map(|i| i + n).collect();
  println!("{}", if a[2] == "text" { by_kind(&a[1], &a[3], k, named(keys), named(asked), named(absent)) } else { by_kind(&a[1], &a[3], k, keys, asked, absent) });
}
