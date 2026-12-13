require '<%= target_name %>/lib/cfs_globals.rb'

# Get OSAL Max CPU Configuration
os_max_cpus  = Integer("<%= cfs_max_os_cpus %>")
os_max_tasks = $cfs_os_max_tasks

# Get endian setting
is_little_endian = if $cfs_globals_endianness == "LITTLE_ENDIAN"
  true
else
  false
end  

# Calculate dynamic byte widths
mask_bytes = (os_max_cpus + 7) / 8

# Calculate compiler padding before the 32-bit Type enum (Struct offset is 22 + 2*mask_bytes)
pre_enum_offset = 22 + (2 * mask_bytes)
padding_bytes = (4 - (pre_enum_offset % 4)) % 4

struct_bytes = 22 + (2 * mask_bytes) + padding_bytes + 4 + 4

# Prompt for dump file to read
file = open_file_dialog("Open Task Affinity Dump File", "Select Task Affinity Dump File", filter: nil)

# Read dump file
raw = file.read()[64..-1]

data = {
  'CORES_CONFIGURED' => raw[0,2].unpack1(is_little_endian ? 'v' : 'n'),
  'TA_CORES_MAX'     => raw[2,2].unpack1(is_little_endian ? 'v' : 'n')
}

type_map = {0 => 'OS_DEFAULT', 1 => 'MASK', 2 => 'ADDED'}
stat_map = {0 => 'UNKNOWN', 1 => 'OK', 2 => 'ERROR'}

# Dynamic unpack string: String(20), SET_PRIO(8), PRIO(8), Mask(X), OS_Mask(X), Padding(X), Type(32), Status(32)
# 'a' is string, 'a*' grabs bytes, 'x' skips padding, 'V' is 32-bit unsigned LE | 'N' is 32-bit unsigned BE
unpack_fmt = "Z20 C C a#{mask_bytes} a#{mask_bytes} x#{padding_bytes} "
unpack_fmt += is_little_endian ? "V V" : "N N"

num_tasks = (raw.length - 4) / struct_bytes

raw[4..-1].unpack(unpack_fmt * num_tasks).each_slice(7).with_index do |t, i|
  break if i >= os_max_tasks

  set_prio_val = t[1].to_i
  prio_val = t[2].to_i
  
  # Combine array of arbitrary bytes (from unpack('C*')) into a single integer
  if $cfs_globals_endianness == "LITTLE_ENDIAN"
    mask_val  = (t[3].unpack('C*')).reverse.reduce(0) { |acc, b| (acc << 8) | b }
    os_mask_val = (t[4].unpack('C*')).reverse.reduce(0) { |acc, b| (acc << 8) | b }
  else
    mask_val  = (t[3].unpack('C*')).reduce(0) { |acc, b| (acc << 8) | b }
    os_mask_val = (t[4].unpack('C*')).reduce(0) { |acc, b| (acc << 8) | b }
  end

  type_str = type_map[t[5]] || 'OS_DEFAULT'
  stat_str = stat_map[t[6]] || 'UNKNOWN'

  data.merge!("TASK_NAME_#{i}"       => t[0].strip,
              "TA_SET_PRIORITY_#{i}" => set_prio_val,
              "TA_PRIORITY_#{i}"     => prio_val,
              "TA_MASK_#{i}"         => mask_val,
              "TA_FROM_OS_#{i}"      => os_mask_val,
              "TA_TYPE_#{i}"         => type_str,
              "TA_STATUS_#{i}"       => stat_str)
end

inject_tlm('<%= target_name %>', 'CFE_TA_AFFINITY_FILE', data)

# File object delete
file.delete

