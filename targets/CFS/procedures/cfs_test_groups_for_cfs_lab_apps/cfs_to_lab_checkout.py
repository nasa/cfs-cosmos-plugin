from openc3.script.suite import Group


class cfs_test_group_cfs_to_lab_checkout(Group):
    """Quick TO_LAB command checkout for CI smoke testing."""

    def test_cfs_to_lab_checkout(self):
        """Send safe TO_LAB commands in one batch and verify the command counter."""
        target = "<%= target_name %>"
        hk_packet = f"{target} TO_LAB_HK"
        output_ip = "<%= global_tlm_output_ip %>"

        Group.print(f"TO_LAB checkout test on {target}")
        set_line_delay(0.0)

        # Enable telemetry before reading the command counter. Repeating this
        # command in the batch below verifies that ENABLE_OUTPUT is accepted.
        cmd(f"{target} TO_LAB_CMD_ENABLE_OUTPUT with DEST_IP '{output_ip}'")
        wait_check_packet(target, "TO_LAB_HK", 1, 10)

        cmd_count = tlm(f"{hk_packet} COMMAND_COUNTER")
        cmd_error_count = tlm(f"{hk_packet} COMMAND_ERROR_COUNTER")

        # Keep the smoke test fast and state-safe. Subscription-mutating
        # ADD_PACKET, REMOVE_PACKET and REMOVE_ALL commands remain covered by
        # the full TO_LAB functional test, which restores the default table.
        set_line_delay(0.15)
        cmd(f"{target} TO_LAB_CMD_ENABLE_OUTPUT with DEST_IP '{output_ip}'")
        cmd(f"{target} TO_LAB_CMD_NOOP")
        cmd(f"{target} TO_LAB_CMD_SEND_DATA_TYPES")
        set_line_delay(0.0)

        # Check the batch once rather than waiting after each command.
        wait_check(f"{hk_packet} COMMAND_COUNTER == {cmd_count + 3}", 10)
        check(f"{hk_packet} COMMAND_ERROR_COUNTER == {cmd_error_count}")

        cmd(f"{target} TO_LAB_CMD_RESET_COUNTERS")
        wait_check(f"{hk_packet} COMMAND_COUNTER == 0", 10)

    def setup(self):
        pass

    def teardown(self):
        pass
