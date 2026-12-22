"""讀 Swift 原始碼裡的字串（打包和檢查共用）。"""


def swift_literals(src):
    """(開頭, 結尾, 原文)；插值換成 {0}、{1}…，插值裡面的字串另外列出"""
    out, n = [], len(src)

    def string(i):                                   # i 在開頭的引號
        s, key, k = i, "", 0
        i += 1
        while src[i] != '"':
            if src[i] == "\\":
                c = src[i + 1]
                if c == "(":
                    key += "{%d}" % k
                    k += 1
                    i = code(i + 2, True)
                    continue
                if c == "u":
                    j = src.index("}", i)
                    key += chr(int(src[i + 3:j], 16))
                    i = j + 1
                    continue
                key += {"n": "\n", "t": "\t", "0": "\0"}.get(c, c)
                i += 2
                continue
            key += src[i]
            i += 1
        out.append((s, i + 1, key))
        return i + 1

    def code(i, stop):
        depth = 0
        while i < n:
            c = src[i]
            if src.startswith("//", i):
                i = src.find("\n", i)
                if i < 0:
                    return n
            elif src.startswith("/*", i):
                i = src.index("*/", i) + 2
            elif src.startswith('#"', i):
                i = src.index('"#', i + 2) + 2
            elif src.startswith('"""', i):
                i = src.index('"""', i + 3) + 3
            elif c == '"':
                i = string(i)
            else:
                if c == "(":
                    depth += 1
                elif c == ")":
                    if stop and depth == 0:
                        return i + 1
                    depth -= 1
                i += 1
        return i
    code(0, False)
    return out
