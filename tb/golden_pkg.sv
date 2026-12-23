// Independent reference model: plain 64-bit integer arithmetic, no pipeline.
package golden_pkg;
    localparam int FRAC = 21;
    function automatic int golden(longint cx, longint cy, int max_iter);
        longint x = 0, y = 0, nx;
        int n = 0;
        while (n < max_iter && (x*x + y*y) <= (64'sd4 <<< (2*FRAC))) begin
            nx = ((x*x - y*y) >>> FRAC) + cx;
            y  = ((2*x*y) >>> FRAC) + cy;
            x  = nx;
            n++;
        end
        return n;
    endfunction
    function automatic int next_step(int s);
        return (s <= 32) ? 22937 : s - (s >>> 4);
    endfunction
    function automatic longint fix(real v);
        return longint'($rtoi(v * (2.0**FRAC)));
    endfunction
endpackage
