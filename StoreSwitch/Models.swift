import ApplePackage
import Foundation

/// 地区代码 -> 中文名（常用地区，其余显示代码本身）
enum RegionName {
    static let names: [String: String] = [
        "CN": "中国大陆", "US": "美国", "JP": "日本", "HK": "中国香港",
        "TW": "中国台湾", "KR": "韩国", "GB": "英国", "SG": "新加坡",
        "AU": "澳大利亚", "CA": "加拿大", "DE": "德国", "FR": "法国",
        "MO": "中国澳门", "MY": "马来西亚", "TH": "泰国", "VN": "越南",
        "PH": "菲律宾", "ID": "印度尼西亚", "IN": "印度", "RU": "俄罗斯",
        "BR": "巴西", "MX": "墨西哥", "IT": "意大利", "ES": "西班牙",
        "NL": "荷兰", "CH": "瑞士", "SE": "瑞典", "NZ": "新西兰",
    ]

    static func display(_ code: String) -> String {
        names[code] ?? code
    }
}

extension Account {
    /// 账号所属地区代码，如 US / JP / CN
    var countryCode: String {
        Configuration.countryCode(for: store) ?? "??"
    }

    var regionDisplayName: String {
        RegionName.display(countryCode)
    }
}

