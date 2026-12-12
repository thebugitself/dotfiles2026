function recon --description "Bug bounty recon pipeline: recon <domain> [outdir]"
    if test (count $argv) -lt 1
        echo "usage: recon <domain> [outdir]"
        echo "  runs: subfinder -> httpx -> katana/gau/waybackurls -> gf -> nuclei"
        return 1
    end
    set d $argv[1]
    set out $HOME/recon/$d
    test (count $argv) -ge 2; and set out $argv[2]
    mkdir -p $out
    echo "[*] target=$d out=$out"

    echo "[1/6] subdomain enum (subfinder)"
    subfinder -d $d -silent 2>/dev/null | anew $out/subs.txt | wc -l | xargs echo "  subs:"

    echo "[2/6] live host probe (pd-httpx)"
    cat $out/subs.txt 2>/dev/null | pd-httpx -silent -status-code -title -tech-detect -o $out/live.txt 2>/dev/null
    awk '{print $1}' $out/live.txt 2>/dev/null | anew $out/urls_base.txt | wc -l | xargs echo "  live:"

    echo "[3/6] crawl (katana)"
    cat $out/urls_base.txt 2>/dev/null | katana -d 3 -silent 2>/dev/null | anew $out/urls.txt >/dev/null
    echo "[4/6] archives (gau + waybackurls)"
    gau $d 2>/dev/null | anew $out/urls.txt >/dev/null
    waybackurls $d 2>/dev/null | anew $out/urls.txt >/dev/null
    wc -l < $out/urls.txt | xargs echo "  urls:"

    echo "[5/6] gf patterns (idor/ssrf/redirect/sqli/lfi/rce)"
    for p in idor ssrf redirect sqli lfi rce ssti
        gf $p < $out/urls.txt 2>/dev/null | anew $out/gf_$p.txt >/dev/null
        test -f $out/gf_$p.txt; and wc -l < $out/gf_$p.txt | xargs echo "  $p:"
    end

    echo "[6/6] JS files + secrets"
    grep -Ei '\.js(\?|$)' $out/urls.txt 2>/dev/null | sort -u > $out/jsfiles.txt
    wc -l < $out/jsfiles.txt | xargs echo "  js files:"
    echo "[*] done -> $out"
    echo "    next: nuclei -l $out/live.txt -severity high,critical | trufflehog filesystem ./js"
end
