//TEST:SIMPLE(filecheck=WGSL): -target wgsl -entry computeMain -stage compute

// WGSL discovers template lists before parsing: an identifier followed by `<` starts a
// candidate, a later `>` at the same bracket depth closes it, and a comma does not end the
// candidate (https://www.w3.org/TR/WGSL/#template-lists-sec). Comparison arguments of one
// call therefore pair with each other: `pick(a < b, c > d)` reads back as a call with a
// single templated argument, and even the `>` of `>=` closes a pending candidate. The WGSL
// emitter parenthesizes every relational comparison, so the `<` sits inside its own nesting
// level, whose closing `)` pops the candidate before a later `>` can pair with it. Equality
// comparisons are left alone: `==` can neither start nor close a template list.
//
// The inputs are derived from SV_DispatchThreadID so the comparisons are applied to runtime
// values; comparisons of compile-time constants are folded away before emission and would not
// exercise this path.

RWStructuredBuffer<float> buf;

[noinline] bool2 compare(float a, float b)
{
    //WGSL: return vec2<bool>((a{{.*}} < b{{.*}}), (a{{.*}} > b{{.*}}));
    return bool2(a < b, a > b);
}

[noinline] float pick(bool x, bool y)
{
    return x && y ? 1.0 : 0.0;
}

[shader("compute")]
[numthreads(1, 1, 1)]
void computeMain(uint3 tid: SV_DispatchThreadID)
{
    float a = float(tid.x) + buf[0];
    float b = float(tid.y) + buf[1];

    bool2 c = compare(a, b);
    float r1 = pick(c.x, c.y);
    // The `>` of `>=` in the second argument closes the candidate the first argument opened.
    //WGSL: pick_{{.*}}((a{{.*}} < b{{.*}}), (a{{.*}} >= b{{.*}}))
    float r2 = pick(a < b, a >= b);
    // `==` cannot open or close a template list, so it stays unparenthesized.
    //WGSL: pick_{{.*}}(a{{.*}} == b{{.*}}, (a{{.*}} > b{{.*}}))
    float r3 = pick(a == b, a > b);

    buf[2] = r1;
    buf[3] = r2;
    buf[4] = r3;
}
