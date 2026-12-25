
use std::hint::black_box as bb;
#[derive(Clone, Copy)] struct P { a: i64, b: i64, c: i64 }
#[inline(never)] fn push(n: i64, mut v: Vec<i64>) -> Vec<i64> { for i in 0..n { v.push(i) } v }
#[inline(never)] fn walk(v: &[i64], mut s: i64) -> i64 { let mut i = 0; while i != v.len() { s = s.wrapping_add(v[i]); i += 1 } s }
#[inline(never)] fn pmake(n: i64) -> Vec<P> { let mut v = Vec::new(); for i in 0..n { v.push(P { a: i, b: i, c: 1 }) } v }
#[inline(never)] fn pwalk(v: &[P], mut s: i64) -> i64 { for x in v { s += x.a + x.c } s }
#[inline(never)] fn set_all(v: &[i64], r: i64) -> Vec<i64> { let mut w = v.to_vec(); for x in w.iter_mut() { *x += r } w }
#[inline(never)] fn push8(n: i64) -> Vec<u8> { let mut v = Vec::new(); for i in 0..n { v.push(i as u8) } v }
#[inline(never)] fn walk8(v: &[u8], mut s: i64) -> i64 { for x in v { s += *x as i64 } s }
fn random_numbers(n: i64, below: i64) -> Vec<i64> { let mut seed = 42i64; (0..n).map(|_| { let x = (seed >> 8) % below; seed = (seed.wrapping_mul(1103515245) + 12345) & 0x7FFFFFFF; x }).collect() }
fn again(k: i64, once: &dyn Fn(i64) -> i64) -> i64 { let mut s = 0i64; let mut k = k; while k > 0 { s = s.wrapping_add(once(k)); k -= 1 } s }
fn l<T>(v: Vec<T>) -> i64 { bb(&v); v.len() as i64 }
fn main() {
  let a: Vec<String> = std::env::args().collect(); let op = a[1].as_str(); let n: i64 = a[2].parse().unwrap(); let k: i64 = a[3].parse().unwrap();
  let vec = push(n, vec![]); let vec2 = push(n, vec![]); let pv = pmake(n); let w: Vec<String> = (0..n).map(|i| format!("word{i}")).collect();
  let v8 = push8(n); let mix = random_numbers(n, 1000000); let few = random_numbers(n, 8);
  let _ = pv.iter().map(|p| p.b).sum::<i64>();
  let o = match op {
    "none" => again(k, &|r| r & n),
    "make push" => again(k, &|_| l(push(n, Vec::new()))),
    "make sized" => again(k, &|_| l(push(n, Vec::with_capacity(n as usize)))),
    "walk" => again(k, &|r| walk(bb(&vec), r)),
    "fold" => again(k, &|r| bb(&vec).iter().fold(r, |s, x| s.wrapping_add(*x))),
    "map" => again(k, &|r| l(bb(&vec).iter().map(|x| x + r).collect::<Vec<i64>>())),
    "filter every other" => again(k, &|r| l(bb(&vec).iter().copied().filter(|x| x & 1 == r & 1).collect::<Vec<i64>>())),
    "filter random" => again(k, &|r| l(bb(&mix).iter().copied().filter(|x| x & 1 == r & 1).collect::<Vec<i64>>())),
    "filter few" => again(k, &|r| l(bb(&vec).iter().copied().filter(|x| x & 63 == r & 63).collect::<Vec<i64>>())),
    "append" => again(k, &|r| l([bb(&vec).as_slice(), &[r]].concat())),
    "records make" => again(k, &|_| l(pmake(n))),
    "records walk" => again(k, &|r| pwalk(bb(&pv), r)),
    "contains text" => again(k, &|r| if bb(&w).iter().any(|x| x == bb("nothing")) { 1 } else { r }),
    "copy and set all" => again(k, &|r| l(set_all(bb(&vec), r))),
    "reverse" => again(k, &|r| l(bb(&vec).iter().rev().copied().collect::<Vec<i64>>()) + r),
    "slice half" => again(k, &|r| l(bb(&vec)[n as usize / 2..].to_vec()) + r),
    "contains number" => again(k, &|r| if bb(&vec).contains(&bb(-1 - (r & 1))) { 1 } else { r }),
    "equal" => again(k, &|r| if bb(&vec) == bb(&vec2) { r } else { 1 }),
    "bytes push" => again(k, &|_| l(push8(n))),
    "bytes walk" => again(k, &|r| walk8(bb(&v8), r)),
    "sort random" => again(k, &|r| { let mut m = bb(&mix).clone(); m.sort(); l(m) + r }),
    "sort sorted" => again(k, &|r| { let mut m = bb(&vec).clone(); m.sort(); l(m) + r }),
    "sort repeated" => again(k, &|r| { let mut m = bb(&few).clone(); m.sort(); l(m) + r }),
    _ => panic!("unknown") };
  println!("{o}");
}
