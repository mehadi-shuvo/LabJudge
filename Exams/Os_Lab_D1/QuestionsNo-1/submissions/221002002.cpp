#include <iostream>
#include <algorithm>
using namespace std;

int main() {
    int a, b, c;

    if (!(cin >> a >> b >> c)) return 1;

    cout << max({a, b, c}) << '\n';

    return 0;
}
