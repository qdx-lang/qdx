package main

import (
	"fmt"
	"maps"
	"os"
	"strconv"
)

func shuffled(n, seed int64) []int64 {
	v := make([]int64, n)
	for i := range v {
		v[i] = int64(i)
	}
	for i := n - 1; i >= 1; i-- {
		seed = (seed*1103515245 + 12345) & 0x7FFFFFFF
		j := (seed >> 8) % (i + 1)
		v[i], v[j] = v[j], v[i]
	}
	return v
}

func named(v []int64) []string {
	s := make([]string, len(v))
	for i, x := range v {
		s[i] = fmt.Sprintf("name_%d_of@compiler/check", x*7919)
	}
	return s
}

//go:noinline
func build[K comparable](keys []K) map[K]int64 {
	m := map[K]int64{}
	for i, k := range keys {
		m[k] = int64(i)
	}
	return m
}

//go:noinline
func look[K comparable](m map[K]int64, keys []K) int64 {
	var s int64
	for _, k := range keys {
		if v, ok := m[k]; ok {
			s += v
		} else {
			s++
		}
	}
	return s
}

func run[K comparable](op string, k int64, keys, asked, absent []K) int64 {
	m := build(keys)
	var s int64
	for r := range k {
		switch op {
		case "none":
			s += r & 1
		case "build":
			s += int64(len(build(keys))-len(keys)) + r
		case "find":
			s += look(m, asked) + r
		case "miss":
			s += look(m, absent) + r
		case "walk":
			for _, v := range m {
				s += v
			}
			s += r
		case "build and remove":
			t := build(keys)
			for _, x := range asked {
				delete(t, x)
			}
			s += int64(len(t)) + r
		case "change a copy":
			t := maps.Clone(m)
			t[asked[r%int64(len(asked))]] = r
			s += int64(len(t)-len(keys)) + r
		default:
			panic("unknown")
		}
	}
	return s
}

func main() {
	n, _ := strconv.ParseInt(os.Args[4], 10, 64)
	k, _ := strconv.ParseInt(os.Args[5], 10, 64)
	keys, asked := shuffled(n, 42), shuffled(n, 7)
	absent := make([]int64, n)
	for i, x := range asked {
		absent[i] = x + n
	}
	if os.Args[2] == "text" {
		fmt.Println(run(os.Args[3], k, named(keys), named(asked), named(absent)))
	} else {
		fmt.Println(run(os.Args[3], k, keys, asked, absent))
	}
}
